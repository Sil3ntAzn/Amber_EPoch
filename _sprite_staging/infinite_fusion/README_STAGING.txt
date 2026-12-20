Infinite Fusion Sprite Staging Layout
=====================================
  Battlers/        Base species PNGs (<dex_id>.png or <dex_id>/<dex_id>.png)
  CustomBattlers/  2-way fusion PNGs (<head_id>.<body_id>.png + a/b/c alt suffixes)
  triples/         Triple Fusion PNGs (zekyushiram.png or 349.350.351.png + alts)

Run:
  python tools/port_all_if_sprites.py --manifest-only
  python tools/port_all_if_sprites.py --port-all
