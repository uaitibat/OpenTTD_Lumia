# OpenTTD Lumia — toque estilo celular (abordagem A)

## Intent e why

O usuário quer jogar no Lumia 640 LTE como no port Android: o dedo é o mouse. Hoje o toque chega como cursor/mouse em UWP; `DrawMouseCursor()` já foi desligado no build UWP, mas o comportamento de entrada continua de desktop. A meta é tocar no alvo e agir ali, sem mover um cursor separado, mantendo HUD/escala sob controle do próprio OpenTTD.

## Goals

- Toque simples (tap) gera clique esquerdo na posição tocada.
- Arrastar com um dedo sustenta o botão esquerdo, para ferramentas de construção/arrasto.
- Dois dedos rolam o mapa, como no Android.
- Pressionar e segurar (~500 ms) gera clique direito, para ações que o OpenTTD espera de mouse direito.
- Nenhum cursor desenhado pelo OpenTTD no build UWP (já implementado).
- Nenhuma duplicação de evento: toque não deve virar mouse sintético além da tradução controlada.

## Non-goals

- Redesenhar a interface do OpenTTD para mobile.
- Pinch-zoom nesta primeira versão.
- Arrastar diálogos para a borda nesta primeira versão.
- Reativar save/autosave; está fora do escopo atual por pedido do usuário.
- Forçar resolução, GUI zoom ou font zoom no código. A escala continua vinda da configuração salva pelo jogo.

## Constraints

- UWP ARM32, Windows 10 Mobile 1703+, SDL2 2.32.8 estático compilado no GitHub Actions (`windows-2022`).
- Build e publicação acontecem em `.github/workflows/build-appx.yml`, release única `lumia-latest`.
- Estado atual estável: `1.11.2.51`. Qualquer mudança precisa subir a versão para sideload.
- O OpenTTD upstream 1.11.2 não trata `SDL_FINGERDOWN/UP/MOTION`; o port Android usa emulação de mouse da SDL 1.2, não código do OpenTTD.
- Tentativa anterior em `packaging/patch-sdl2.ps1` trocou `WINRT_IsTouchEvent` inteiro e quebrou o step `Build SDL2`. Não repetir esse formato: patch estreito, com validação explícita e falha rápida.

## Approaches consideradas

- **A — traduzir eventos de dedo na camada SDL/OpenTTD (escolhida).** Consumir `SDL_FINGERDOWN`, `SDL_FINGERMOTION`, `SDL_FINGERUP`, converter para os eventos de mouse que o OpenTTD já entende e desligar o mouse sintético da SDL. Não altera simulação, GUI ou save. É a mesma ideia da emulação Android e é reversível.
- **B — traduzir toque no driver de vídeo do OpenTTD.**Mais controlável para gestos, porém mexe em `sdl2_v.cpp` e aumenta a superfície de risco no motor.
- **C — Direct Manipulation nativa do Windows.** Mais “nativa”, porém bem maior e demorada para acertar no Lumia.

## How

1. No build da SDL2, adicionar patch estreito em `SDL_winrtpointerinput.cpp` ou, preferencialmente, desativar a síntese de mouse por toque com `SDL_HINT_TOUCH_MOUSE_EVENTS=0` e tratar os eventos de dedo no OpenTTD.
2. No `VideoDriver_SDL_Base::PollEvent()` (`openttd/src/video/sdl2_v.cpp`), adicionar casos para `SDL_FINGERDOWN`, `SDL_FINGERMOTION`, `SDL_FINGERUP`:
   - converter `ev.tfinger.x/y` (0..1) para coordenadas da janela;
   - gerar `SDL_MOUSEMOTION` e `SDL_MOUSEBUTTONDOWN/UP` com `which = SDL_TOUCH_MOUSEID`;
   - manter estado por `fingerId` para transformar arrasto em botão sustentado;
   - com dois dedos, converter o delta do centroide em eventos de rolagem;
   - com timeout de ~500 ms sem movimento, converter em botão direito.
3. Manter `DrawMouseCursor()` desligado em `OTTD_UWP` e não reintroduzir forçamento de `gui_zoom`.
4. Atualizar o workflow para validar o patch e publicar versão nova (`1.11.2.52` ou superior).
5. Validar no Lumia com prints e log: toque em botão do menu, clique em tile, arrasto de construção, rolagem com dois dedos, clique direito por long-press.

## Decisões do builder (marcadas como minhas, não do usuário)

- Long-press de ~500 ms: ao disparar, o botão esquerdo é solto e o direito passa a ser sustentado até o dedo levantar. Se não houver movimento, é um clique direito; se houver, é um arrasto com botão direito. Isso preserva demolição e ferramentas que usam right-drag.
- Segundo dedo durante um arrasto de construção: o arrasto esquerdo fica suspenso enquanto os dois dedos rolam o mapa e é retomado quando um dedo levanta. Evita pintar tiles acidentalmente durante a rolagem.
- Rolagem com dois dedos afeta apenas o viewport do mapa, não qualquer janela sob o dedo, e segue o conteúdo no sentido do movimento dos dedos.
- Implementação aplicada: desligar `SDL_HINT_TOUCH_MOUSE_EVENTS` e `SDL_HINT_MOUSE_TOUCH_EVENTS` no entry point UWP e traduzir `SDL_FINGERDOWN/MOTION/UP` diretamente no `PollEvent()` do `sdl2_v.cpp`. Isso foi necessário para que o long-press não disparasse um clique esquerdo antes do clique direito. O comportamento visível para tap/arrasto permanece o mesmo que o usuário confirmou (“só 1 clique”).

## What's left to the builder

- Escolher entre injetar eventos SDL sintéticos via `SDL_PushEvent` ou chamar diretamente os handlers internos do OpenTTD (`HandleMouseEvents`), conforme o que compilar de forma mais segura no SDL2 UWP.
- Ajustar os limiares de long-press e de delta de rolagem após teste no aparelho.
- Remover ou deixar `packaging/patch-sdl2.ps1` sem uso, conforme o patch final.

## Resposta do usuário

- “Só 1 clique”: um toque direto já gera o clique, sem gesto extra. Portanto **mantemos a síntese de mouse da SDL** para tap/arrasto básicos.

## Decisão final do usuário

- Depois dos testes no aparelho, o usuário optou por **não usar pinça**: o zoom passa a ser feito pelos botões `+`/`-` do HUD, porque o zoom por estágios é a lógica natural do OpenTTD.
- Arrastar com um dedo foi mantido como **movimento do mapa** (`gui.scroll_mode = VSM_MAP_LMB`).
- O patch de gestos de pinça foi removido; os eventos de mouse sintético da SDL continuam cuidando de clique e arrasto.
