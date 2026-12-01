= Introduction
A large part of eukaryotic genome is transcripted in *_non-coding RNA_* (*ncRNAs*), molecules that don't encode proteins, but play a fundamental role in regulating gene expression and cellurlar homeostasis @hombach2016non.  
All the *ncRNA* don't act as isolated entities; rather, their interactions give rise to complex regulatory networks that govern the cellular functions, particularly at the post-transcriptional level @hombach2016non. Furthermore, alterations in these regulatory networks are envolved in many human being diseases, including lung cancer, leukemia and neurodegenerative disorders. Therefore, studying the interaction between *ncRNA* sequences is becoming increasingly important for developing new RNA-based terapies @winkle2021noncoding.  
Several classes of ncRNAs can be identified based on their structure, length and function @hombach2016non. This project focuses on interactions between *_small nucleolar RNA (snoRNA)_* and *_long non-coding RNA (lncRNA)_*.  
*_snoRNAs_* are small RNA molecules, typically consisting of 60-300 nucleotides, that are primarly located in the nucleolus. This class of *ncRNAs* guides essential chemical modifications of other RNA molecules (e.g., ribosomial RNA), thereby contribuiting to proper cellular functioning and survival @hombach2016non.  
*_lncRNAs_*, normally incorporating more than 200 nucleotides, represent the sequences that check when and how much genes are active or not. This class of RNA works directly on DNA or regulating other RNAs function @hombach2016non.  
*_lncRNAs_* and *_snoRNAs_* collaborate in two main ways:
- Sometimes *_lncRNAs_* act as "containers" from which *_snoRNA_* themselves originate;
- In other cases, *_snoRNAs_* and *_lncRNAs_* form hybrid structures called _SNO-lncRNAs_, which interact with regulatory proteins and contribute to the control of RNA processing, alternative splicing and ribosome biognesis @xing2018processing @ulitsky2018interactions.  
Sistematically identifying which *_lncRNAs_* interacts with specific *_snoRNAs_* is fundamental to understanding the architecture of these regulatory circuits.

== The problem
Identifying *_lncRNA-snoRNA_* interactions experimentally remains a major bottleneck. Although high-throughput wet-lab techniques can map RNA-RNA interactions directly, they're costly, technically demanding and time-consuming @lu2016rna. Moreover, given the vast number of possible *_lncRNA-snoRNA_* combinations, exhaustively testing every condidate pair in the laboratory is unfeasible.  
Computational approaches are therefore essential to rapidly screen thousands of candidate pairs and prioritize the most promising ones for experimental validation.  
In this project, the task is formulated as a binary classification problem: given a pair of RNA molecules (represented through their nucleotide sequences and benchmarked against biological metadata, such as species, RNA type, length and other annotated features), the goal is to predict whether they interact (1) or not (0). Beyond the biological complexity of RNA folding and binding, this setting presents notable machine learning challenges: the lack of proven negative examples and the challenge of predicting interactions for completely new RNAs.


== State of art