# Buscador de Carros Baratos (Ruby on Rails)

Aplicacao Rails para procurar **carros baratos na internet** e exibir os anuncios em uma pagina web.

## Como funciona

- Interface web com filtros:
  - palavra-chave (modelo, marca, etc.)
  - preco maximo
  - CEP/ZIP
- Busca online em anuncios da internet (Autotrader)
- Exibicao dos resultados com:
  - titulo
  - preco
  - localizacao
  - quilometragem
  - link para o anuncio original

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

- `app/services/autotrader_car_search.rb`: servico de busca e parse dos anuncios
- `app/controllers/pages_controller.rb`: recebe os filtros e aciona o servico
- `app/views/pages/home.html.erb`: pagina de busca e lista de resultados
