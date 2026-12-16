# ART_BIBLE.md — Direção Visual Procedural
- **Paleta Base:** Tons frios de cinza-ardósia (`#1b222c`), verde-musgo seco (`#3d4f3d`) e ocre enferrujado (`#8c4a27`), contrastando com esporos bioluminescentes ciano/âmbar e faróis dinâmicos.
- **Iluminação 2D:** `PointLight2D` nos faróis dos veículos, lanternas, faíscas de atrito e relâmpagos distantes.
- **Otimização:** Camadas distantes de parallax (cidade em ruínas, pinheiros, picos nevados) renderizadas uma vez em textura em memória para manter 60 FPS estáveis em GPUs integradas.
