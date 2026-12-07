# LitoBall no Roblox

Versão Roblox (Luau, online) do LitoBall. Cópia dos scripts que estão no lugar "Bola de Lito" do Roblox Studio.

## Estrutura

| Pasta | No Studio | O que é |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | Catálogo, tipos, remotes e IDs das imagens (cliente e servidor) |
| `src/server` | `ServerScriptService.Server` | Estado autoritativo dos perfis e validação de todos os pedidos |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | Só interface: telas, páginas e componentes |

Todos os scripts usam `--!strict`. O cliente nunca muda moedas, perfil ou inventário: ele pede ao servidor pelos remotes em `ReplicatedStorage.Remotes`, e o servidor valida tipo, valores e frequência (`RemoteGateway`).

## Imagens

`../roblox_assets` guarda as imagens enviadas ao Roblox. São todas desenhos próprios gerados do HTML/CSS do jogo (ícones, molduras, fundos, bandeiras). Não enviar ao Roblox artes de personagens, imagens sugestivas, logos ou marcas reais. `../roblox_assets_nao_enviar` guarda o que ficou de fora.

## Etapas

1. Interface (feita)
2. Modo Treino Livre: campo, bola, chute e física
3. Poderes, um de cada vez
4. Partidas online 1v1 até 5v5
5. Loja, inventário, missões e salvamento (DataStore)
