import torch
import torch.nn as nn

# Every model: input (batch, input_dim) float32 -> output (batch,) logits.

def get_model_info(model):
    print(model)
    print("\n Parameters:", sum(p.numel() for p in model.parameters()))

class MLPBase(nn.Module):
    def __init__(self, input_dim, hidden_dim=1024, num_layers=4, dropout=0.2):
        super().__init__()
        layers = []
        d = input_dim
        for _ in range(num_layers):
            layers += [nn.Linear(d, hidden_dim), nn.BatchNorm1d(hidden_dim), nn.ReLU(), nn.Dropout(dropout)]
            d = hidden_dim
        layers.append(nn.Linear(hidden_dim, 1)) # last layer return a single logit
        self.net = nn.Sequential(*layers) # chain the layers together

    def forward(self, x): # (batch, input_dim) -> (batch,) 1D tensor of logits
        return self.net(x).view(-1) # return a 1D tensor of logits, the dimension is (batch_size, 1) but we want (batch_size,)

class SiameseMLP(nn.Module):
    def __init__(self, input_dim, hidden_dim=256, num_layers=4, dropout=0.2):
        super().__init__()
        assert input_dim % 2 == 0, f"input_dim must be even"
        self.rna_dim = input_dim // 2 # dimension of each RNA embedding

        enc_layers = []
        d = self.rna_dim
        for _ in range(num_layers):
            enc_layers += [
                nn.Linear(d, hidden_dim), # linear transformation from d to hidden_dim
                nn.LayerNorm(hidden_dim), # normalize each single sample in the batch, not across the batch
                nn.ReLU(), # TODO try LeakyReLU
                nn.Dropout(dropout),
            ]
            d = hidden_dim
        self.encoder = nn.Sequential(*enc_layers)

        pair_dim = 3 * hidden_dim # concatenation of embedddings
        self.head = nn.Sequential (
            nn.Linear(pair_dim, hidden_dim),
            nn.LayerNorm(hidden_dim),
            nn.ReLU(),
            nn.Dropout(dropout),
            nn.Linear(hidden_dim, 1),
        )

    def forward(self, x):
        x_1, x_2 = x.chunk(2, dim=1) # divide the input into two halves
        h_1 = self.encoder(x_1) # embedding of the first RNA
        h_2 = self.encoder(x_2) # embedding of the second RNA
        pair = torch.cat (
            [h_1 + h_2, torch.abs(h_1 - h_2), h_1 * h_2],
            dim = 1
        )
        return self.head(pair).view(-1) # from column vector to row logits vector

class ResidualMLP(nn.Module):

    def __init__(self, input_dim, hidden_dim=512, num_layers=2, dropout=0.2):
        super().__init__()
        # input_dim -> hidden_dim, no skip connection beacuse input and first layer have different dimensions
        self.input_layer = nn.Sequential(
            nn.Linear(input_dim, hidden_dim),
            nn.BatchNorm1d(hidden_dim),
            nn.ReLU(),
            nn.Dropout(dropout),
        )
        # the other layers map from hidden_dim -> hidden_dim
        lay = []
        for _ in range(num_layers - 1):
            block = nn.Sequential(
                nn.Linear(hidden_dim, hidden_dim),
                nn.BatchNorm1d(hidden_dim),
                nn.ReLU(),
                nn.Dropout(dropout),
            )
            lay.append(block)

        self.layers = nn.ModuleList(lay) # mandatory to add skip connections
        self.output_layer = nn.Linear(hidden_dim, 1)

    def forward(self, x):
        h = self.input_layer(x) # input layer
        for layer in self.layers:
            h = h + layer(h) # the layer adds a correction to its input, skip connection
        return self.output_layer(h).view(-1)

class PairAttention(nn.Module):

    def __init__(self, input_dim, d_model=128, num_layers=1, num_heads=4, dropout=0.2):
        super().__init__()
        self.token_dim = input_dim // 4 # get the dimension of each token
        self.project = nn.Linear(self.token_dim, d_model) # each token is projected to d_model
        self.role = nn.Parameter(torch.randn(4, d_model) * 0.02) # act like a positional encoding (weight is learned)

        assert d_model % num_heads == 0, f"d_model must be divisible by num_heads"
        # complete encoder layer, self attention + feedforward + normalization + dropout
        layer = nn.TransformerEncoderLayer(
            d_model=d_model, nhead=num_heads,
            dim_feedforward=2 * d_model,
            dropout=dropout, batch_first=True
        )
        self.encoder = nn.TransformerEncoder(layer, num_layers=num_layers, enable_nested_tensor=False) # stack encoder layer
        # the result of the FNN is a concatenation of the 4 tokens, so the input dimension is 4 * d_model
        self.head = nn.Sequential(
            nn.Linear(4 * d_model, d_model),
            nn.ReLU(),
            nn.Dropout(dropout),
            nn.Linear(d_model, 1),
        ) # this layer return a probability for the pair of RNAs

    def forward(self, x):
        n = x.shape[0]
        # each embedding is split into 4 tokens
        t = x.reshape(n, 4, self.token_dim) # happened for every sample in the batch
        t = self.project(t) + self.role # add position econding to the projected tokens
        t = self.encoder(t)
        t = t.reshape(n, -1) # concatenate the attention tokens into a single vec
        return self.head(t).view(-1)