"""Teach a tiny model that y = 3x + 2. Uses the GPU when there is one."""

import torch

torch.manual_seed(0)
device = "cuda" if torch.cuda.is_available() else "cpu"
x = torch.linspace(-1, 1, 200, device=device).unsqueeze(1)
y = 3 * x + 2

model = torch.nn.Linear(1, 1).to(device)
optimizer = torch.optim.SGD(model.parameters(), lr=0.1)
for _ in range(300):
    optimizer.zero_grad()
    torch.nn.functional.mse_loss(model(x), y).backward()
    optimizer.step()

print(f"torch {torch.__version__} on {device}: y = {model.weight.item():.2f}x + {model.bias.item():.2f}")
