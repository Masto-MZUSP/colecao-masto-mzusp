# Coleção de Mamíferos do MZUSP | Normas para usuários

Normas de uso da Coleção de Mamíferos do [Museu de Zoologia da Universidade de São Paulo (MZUSP)](https://mz.usp.br/) para visitantes, pesquisadores que solicitam empréstimos e instituições ou empresas que depositam material.

A coleção é mantida pelo [Laboratório de Mastozoologia do MZUSP](https://masto-mzusp.github.io/). As normas internas da equipe curatorial ficam em um repositório de acesso restrito; links para esses documentos aparecem marcados com 🔒.

## Conteúdo

| Documento | Para quem |
| --- | --- |
| [Visitas e consulta ao acervo](docs/gestao-do-acervo/visitas.md) | Pesquisadores que vão estudar exemplares na coleção |
| [Material-tipo](docs/gestao-do-acervo/material-tipo.md) | Autores que descrevem espécies ou estudam tipos |
| [Empréstimo de material](docs/transferencia-de-material/emprestimo-saida.md) | Pesquisadores que solicitam empréstimos |
| [Recebimento de exemplares doados](docs/transferencia-de-material/recebimento-doacoes.md) | Pesquisadores, instituições e órgãos que doam material |
| [Depósito de material de licenciamento ambiental](docs/transferencia-de-material/deposito-licenciamento-ambiental.md) | Consultorias e empreendedores que pedem carta de aceite |
| [`templates/planilha-specify-modelo.xlsx`](templates/planilha-specify-modelo.xlsx) | Planilha obrigatória que acompanha todo material depositado |
| [`templates/catalogo-campo-dwc.csv`](templates/catalogo-campo-dwc.csv) | Modelo de catálogo de campo (Darwin Core) |
| [`scripts/validar_catalogo.R`](scripts/validar_catalogo.R) | Validação do catálogo antes da entrega |

## Validar um catálogo de campo

Requer apenas R (≥ 4.0), sem pacotes adicionais.

```bash
Rscript scripts/validar_catalogo.R meu_catalogo.csv templates/lista-referencia-exemplo.csv
```

O script gera `meu_catalogo_validacao.csv`, com uma linha por problema encontrado (erro ou aviso). Corrija os erros antes de enviar o catálogo.

## Contato

Equipe curatorial da Coleção de Mamíferos: joyce.prado@usp.br e jgbarros@usp.br.

## Licença

Textos e documentos: [CC BY 4.0](LICENSE-docs.md). Scripts: [MIT](LICENSE).
