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
