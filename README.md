# Velocity Simulator (Godot 4.5)

## চালানো
Godot 4.5 এ `project.godot` import করে F5।

## কন্ট্রোল
| কাজ | মোবাইল | PC |
|---|---|---|
| হাঁটা / দৌড় | জয়স্টিক, RUN | WASD, Shift |
| ক্যামেরা | ডান দিকে টানুন | মাউস টানুন |
| লাফ / ঘুষি | JUMP / PUNCH | Space / F |
| গাড়ি | CAR / EXIT, <  >  GAS  BRAKE | E, A D W S |
| সময় বদলানো | TIME (দিন / সূর্যাস্ত / রাত) | |
| পজ | II বা back | Esc |

## গ্রাফিক্স
- PBR surface: `shaders/surface.gdshader`, `assets/tex/`
- সূর্যাস্ত ও দিন-রাত: `scripts/day_cycle.gd`
- Emissive জানালা ও আলো: `shaders/window.gdshader`, `glow.gdshader`
- Volumetric আলো (হালকা সংস্করণ): `beam.gdshader`, `pool.gdshader`, `rays.gdshader`
- Screen space reflection (নিজস্ব): `shaders/ssr.gdshaderinc` (পানি-জমা রাস্তা, সমুদ্র)
- Planar reflection: `scripts/reflector.gd` (লবি ও সমুদ্রতীর)
- Boids: `scripts/flock.gd` (পাখি, মাছ)
- Particle: `scripts/fx.gd`
- Instancing: `scripts/city.gd` (MultiMesh)
- Quality অনুযায়ী কী চালু থাকে: `scripts/globals.gd` (`QUALITY`)

## APK
PC তে export templates, OpenJDK 17, Android SDK সেট করে Project > Export > Android।
আগের APK এর উপর update করতে একই keystore দিয়ে sign করতে হবে।
