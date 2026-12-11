# OpenTTD Lumia — otimização leve (abordagem A)

## Intent

Reduzir a lentidão durante gameplay no Lumia 640, sobretudo ao trocar de zoom e ao arrastar o mapa, sem alterar resolução, escala, toque ou saves já aprovados.

## Goals

- Substituir `8bpp-optimized` por `8bpp-simple`.
- Limitar a taxa de atualização a 30 FPS.
- Manter 1280x720 nativo, GUI zoom escolhida no jogo, arrasto com um dedo, zoom pelo HUD e save em `LocalState`.

## Non-goals

- Renderizar internamente em resolução menor.
- Forçar zoom de viewport ou escala de interface.
- Reabrir a questão de toque/pinça.

## Constraints

- build UWP ARM32 via GitHub Actions; release única `lumia-latest`; sideload exige bump de versão.

## Approaches

- **A (escolhida):** blitter `8bpp-simple` + `gui.refresh_rate = 30`. Menor risco; mexe só em custo por frame. Trade-off: menos efeitos de cor/animação e movimento menos fluido.
- B: render interno menor com escala para 1280x720; risco de voltar a errar coordenadas de toque.
- C: zoom inicial mais afastado; mudaria a aparência aprovada.

## Design

Após `LoadFromConfig`, aplicar `blitter = "8bpp-simple"` e `_settings_client.gui.refresh_rate = 30`, com logs. Ajustar o default de `gui.refresh_rate` no `settings.ini` para 30. Publicar versão nova; validar no aparelho e comparar atraso de zoom/arrasto.
