# Architecture

## Engine: Godot 4
Chosen because there is no PC: Android builds must run on GitHub-hosted runners.

| | Godot 4 | Unreal Engine 5 |
|---|---|---|
| Android build on GitHub-hosted runners | Practical (small, MIT, headless export) | Not practical: very large install, about 14 GB runner disk, needs Epic-linked source access |
| Editing without a strong PC | Easier | Needs a powerful PC |
| Visual ceiling | Good, more hand work | Higher |
| LAN networking | ENet (UDP, reliable channels) built in | Built-in replication |

Renderer: Mobile (Vulkan), Compatibility as fallback.

## Modules
- `sim/` : C++17 motorcycle dynamics, no engine dependency (to be wrapped with GDExtension)
- planned: data (one file per bike), world/traffic, weather, net, garage, economy, save, audio, UI

## Rules
- Two modes only: Free Ride, and 2-4 player local multiplayer.
- Host is authoritative: clients send inputs; host runs physics, collisions, traffic, weather, finishing.
- Money is an integer count of Poysha (100 = 1 BDT).
- Bike figures come from verified sources for the exact variant; never guessed.
