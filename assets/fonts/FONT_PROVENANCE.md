# Bundled runtime fonts

The project-wide Godot theme uses these bundled fonts so code-native Japanese text does not depend on operating-system font fallback.

## Noto Sans JP Regular

- Upstream: notofonts/noto-cjk, Noto Sans CJK 2.004 Japanese subset.
- Official release asset: https://github.com/notofonts/noto-cjk/releases/download/Sans2.004/16_NotoSansJP.zip
- Release archive SHA-256: `2BBDD2C20F30670B39CA735C96D75F1FDABDB348103E43B820CF17701FD22B18`
- Bundled file: `noto_sans_jp/NotoSansJP-Regular.otf`
- Bundled file SHA-256: `DFF723BA59D57D136764A04B9B2D03205544F7CD785A711442D6D2D085AC5073`
- License: SIL Open Font License 1.1, copied unchanged to `noto_sans_jp/OFL.txt`.
- License SHA-256: `6A73F9541C2DE74158C0E7CF6B0A58EF774F5A780BF191F2D7EC9CC53EFE2BF2`

## Noto Sans Symbols 2 Regular

This small explicit fallback covers the magnifying-glass symbol used by a code-native game-log control. It does not use a system font.

- Upstream: google/fonts commit `ec626514f79f831f1ab848a82114a0ce7e2d6372`.
- Official source: https://raw.githubusercontent.com/google/fonts/ec626514f79f831f1ab848a82114a0ce7e2d6372/ofl/notosanssymbols2/NotoSansSymbols2-Regular.ttf
- Bundled file: `noto_sans_symbols2/NotoSansSymbols2-Regular.ttf`
- Bundled file SHA-256: `7D5FB73B7CA67A6798101741F5D280A3D016A56A197AFCD4199DBB57B4B82A21`
- License: SIL Open Font License 1.1, copied unchanged to `noto_sans_symbols2/OFL.txt`.
- License SHA-256: `B118DD41337806A5D4797052C77CAF3BD096AED783E5EB21B4D11154351E1AC0`

Both font binaries are bundled without modification. The license files and this provenance record are explicitly included by both export presets.
