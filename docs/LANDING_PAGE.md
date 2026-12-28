# Landing page e páginas de temporada

| Rota | O que é |
| --- | --- |
| `/` | Landing page. Quem já está logado continua indo direto para a temporada ativa |
| `/season-1` | Página de campanha da Season 1. `/season-N` para as próximas |
| `POST /landing/events` | Recebe os eventos de analytics das duas páginas |
| `/sitemap.xml` | Sitemap, citado em `public/robots.txt` |

As duas usam `layouts/landing`, separado do layout do app para carregar rápido no
celular. Os textos ficam em `config/locales/landing/{pt,en}.yml`.

## Configuração

| Variável | Sem ela |
| --- | --- |
| `PLAY_STORE_URL` | **Todos os botões de download ficam desativados** (há um aviso no log ao iniciar) |
| `INSTAGRAM_URL` | O link do Instagram não aparece no rodapé |
| `GOOGLE_ANALYTICS_ID` | O Google Analytics não é carregado |
| `META_PIXEL_ID` | O Meta Pixel não é carregado |
| `APP_HOST` (já existia) | As URLs canônicas usam o host da requisição |

`PRIVACY_POLICY_URL` e `TERMS_URL` já existiam e têm valor padrão.

## Assets

Tudo em `app/assets/images/landing/`.

| Pasta | Conteúdo |
| --- | --- |
| `logo/` | Logo recortado em disco branco, para fundos escuros |
| `hero/`, `community/` | Fotos da landing |
| `seasons/` | `season-N-wide.webp`, `season-N-wide-1280.webp`, `season-N-tall.webp` (retrato, celular) |
| `social/` | Imagens de compartilhamento, 1200×630 |
| `icons/` | Ícones SVG ([Lucide](https://lucide.dev), licença ISC) |
| `screenshots/` | Telas reais do app — ver abaixo |

### Screenshots do app

Retrato, 720×1569, `.webp`, sem a barra de status do Android (também aceita
`.png` e `.jpg`). Para trocar uma tela, substitua o arquivo:

- `screenshots/season.webp` — temporada e nível
- `screenshots/weekly_challenges.webp` — desafios semanais
- `screenshots/monthly_challenges.webp` — desafios mensais
- `screenshots/special_challenges.webp` — desafios especiais
- `screenshots/profile.webp` — perfil

Para mudar quais telas aparecem, edite `SCREENSHOTS` em
`app/helpers/landing_helper.rb`, as legendas em `config/locales/landing/` e o
número de colunas e inclinações na seção `#app` de `app/views/home/index.html.erb`.
Uma tela sem arquivo mostra um placeholder.

## Divulgar uma nova temporada

Siga os passos no topo de `config/campaign_seasons.yml`. A lista de desafios e
recompensas vem do próprio jogo: aparece quando existir uma temporada importada
com as mesmas datas de início e fim.

## Analytics

Os eventos vão para a tabela `analytics_events` e, em produção, para o PostHog.

| Evento | Quando |
| --- | --- |
| `landing_page_view` | Visita a `/` |
| `season_page_view` | Visita a `/season-N` |
| `season_cta_click` | Clique em "Conhecer a Season N" na landing |
| `play_store_click` | Clique em qualquer botão da Google Play, nas duas páginas |

Cada um leva `page`, `placement` (qual botão), `campaign`, `locale`, os `utm_*` e
um `visit_id` aleatório que dura até a aba fechar. Não usam cookies.

Os UTMs acompanham a navegação entre as páginas e vão no parâmetro `referrer` do
link da Google Play, o que permite ao Play Console atribuir instalações à campanha.

Google Analytics e Meta Pixel só carregam se o ID estiver configurado **e** o
visitante aceitar no aviso de cookies, que só existe nesse caso. Para outra
ferramenta, escute `landing:track` em `window`.
