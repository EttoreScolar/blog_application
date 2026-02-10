# Buscador de Leiloes de Terrenos (Ruby on Rails)

Aplicacao Rails para procurar **leiloes de terrenos em varios sites da internet** e exibir os resultados em uma pagina web unica.

## Como funciona

- Interface web com filtros:
  - palavra-chave
  - preco maximo
  - regiao/ZIP (opcional)
- Busca online em multiplas fontes:
  - eBay (categoria de leiloes de terrenos)
  - PublicSurplus (real estate auctions)
  - Bid4Assets (featured property auctions)
- Exibicao consolidada de resultados com:
  - titulo
  - fonte
  - preco atual (quando informado)
  - localizacao
  - tempo restante (quando informado)
  - link para o leilao original

## Requisitos

- Ruby 3.2.2
- Bundler
- SQLite3

## Rodando localmente

```bash
bundle install
bin/rails db:prepare
bin/rails server
```

Abra `http://localhost:3000`.

## Testes

```bash
bin/rails test
```

## Estrutura principal

- `app/services/land_auction_search.rb`: agrega e parseia resultados de multiplos sites
- `app/controllers/pages_controller.rb`: recebe filtros e aciona o servico
- `app/views/pages/home.html.erb`: pagina unica de busca e listagem
