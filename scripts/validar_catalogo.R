#!/usr/bin/env Rscript
# ------------------------------------------------------------------------------
# validar_catalogo.R
# Valida um catálogo de campo no formato templates/catalogo-campo-dwc.csv
#
# Uso:
#   Rscript scripts/validar_catalogo.R <catalogo.csv> [lista_referencia.csv]
#
# Saída:
#   <catalogo>_validacao.csv  — uma linha por problema (nivel = ERRO ou AVISO)
#   Código de saída 1 se houver ERRO, 0 caso contrário.
#
# Requer apenas R base (>= 4.0).
# Laboratório de Mastozoologia — MZUSP. Licença MIT.
# ------------------------------------------------------------------------------

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) {
  stop("Uso: Rscript validar_catalogo.R <catalogo.csv> [lista_referencia.csv]")
}
arq_catalogo   <- args[1]
arq_referencia <- if (length(args) >= 2) args[2] else NA

# Garante leitura de acentos mesmo em sessões R sem locale UTF-8
if (!isTRUE(l10n_info()[["UTF-8"]])) {
  for (loc in c("C.UTF-8", "en_US.UTF-8", "pt_BR.UTF-8")) {
    if (nzchar(suppressWarnings(Sys.setlocale("LC_CTYPE", loc)))) break
  }
}

# Lê CSV em UTF-8 (com ou sem BOM), separado por vírgula ou ponto e vírgula
# (o Excel em português salva CSV com ";").
ler_csv <- function(caminho) {
  primeira <- readLines(caminho, n = 1, warn = FALSE, encoding = "UTF-8")
  primeira <- sub("^﻿", "", primeira)
  sep <- if (grepl(";", primeira) && !grepl(",", primeira)) ";" else ","
  df <- read.csv(caminho, sep = sep, colClasses = "character", check.names = FALSE,
                 na.strings = c("", "NA"), fileEncoding = "UTF-8-BOM",
                 strip.white = TRUE)
  names(df) <- trimws(sub("^﻿", "", names(df)))
  df
}

cat_df <- ler_csv(arq_catalogo)
problemas <- list()
registrar <- function(linha, campo, nivel, mensagem) {
  problemas[[length(problemas) + 1]] <<- data.frame(
    linha = linha, campo = campo, nivel = nivel, mensagem = mensagem,
    stringsAsFactors = FALSE)
}

# Linha da planilha (cabeçalho = linha 1)
lin <- seq_len(nrow(cat_df)) + 1
vazio <- function(x) is.na(x) | trimws(x) == ""

# --- 1. Colunas obrigatórias --------------------------------------------------
obrigatorias <- c("institutionCode", "collectionCode", "basisOfRecord",
                  "recordNumber", "recordedBy", "eventDate", "country",
                  "stateProvince", "county", "locality", "decimalLatitude",
                  "decimalLongitude", "geodeticDatum", "scientificName",
                  "identifiedBy", "sex", "preparations", "licencaColeta")

faltando <- setdiff(obrigatorias, names(cat_df))
if (length(faltando) > 0) {
  stop("Colunas obrigatórias ausentes: ", paste(faltando, collapse = ", "),
       "\nUse o cabeçalho de templates/catalogo-campo-dwc.csv.")
}

if (nrow(cat_df) == 0) stop("O catálogo não tem linhas de dados.")

# --- 2. Campos obrigatórios vazios --------------------------------------------
for (col in obrigatorias) {
  idx <- which(vazio(cat_df[[col]]))
  for (i in idx) registrar(lin[i], col, "ERRO", "campo obrigatório vazio")
}

# --- 3. Linha de exemplo esquecida --------------------------------------------
if ("occurrenceRemarks" %in% names(cat_df)) {
  idx <- which(grepl("EXEMPLO", cat_df$occurrenceRemarks, ignore.case = TRUE))
  for (i in idx) registrar(lin[i], "occurrenceRemarks", "ERRO",
                           "linha de exemplo do template; apague antes de enviar")
}

# --- 4. Duplicatas ------------------------------------------------------------
chave_campo <- paste(trimws(cat_df$recordedBy), trimws(cat_df$recordNumber), sep = " :: ")
dup <- which(!vazio(cat_df$recordNumber) &
             (duplicated(chave_campo) | duplicated(chave_campo, fromLast = TRUE)))
for (i in dup) registrar(lin[i], "recordNumber", "ERRO",
                         paste0("número de campo repetido para o mesmo coletor (",
                                cat_df$recordNumber[i], ")"))

if ("catalogNumber" %in% names(cat_df)) {
  cn <- trimws(cat_df$catalogNumber)
  for (i in which(!vazio(cn) & !grepl("^\\d{6}$", cn))) {
    registrar(lin[i], "catalogNumber", "AVISO",
              paste0("número de tombo fora do padrão de seis dígitos com zeros à esquerda (", cn[i], ")"))
  }
  cn <- sub("^0+", "", cn)
  dup <- which(!vazio(cn) & (duplicated(cn) | duplicated(cn, fromLast = TRUE)))
  for (i in dup) registrar(lin[i], "catalogNumber", "ERRO",
                           paste0("número MZUSP repetido (", cn[i], ")"))
}

if ("otherCatalogNumbers" %in% names(cat_df)) {
  tc <- trimws(cat_df$otherCatalogNumbers)
  dup <- which(!vazio(tc) & (duplicated(tc) | duplicated(tc, fromLast = TRUE)))
  for (i in dup) registrar(lin[i], "otherCatalogNumbers", "ERRO",
                           paste0("número de tecido repetido (", tc[i], ")"))
}

# --- 5. Datas -----------------------------------------------------------------
checar_data <- function(col) {
  if (!col %in% names(cat_df)) return(invisible())
  x <- cat_df[[col]]
  for (i in which(!vazio(x))) {
    formato_ok <- grepl("^\\d{4}-\\d{2}-\\d{2}$", x[i])
    d <- if (formato_ok) as.Date(x[i], format = "%Y-%m-%d") else NA
    if (is.na(d)) {
      registrar(lin[i], col, "ERRO", paste0("data inválida ou fora do formato AAAA-MM-DD (", x[i], ")"))
    } else if (d > Sys.Date()) {
      registrar(lin[i], col, "ERRO", paste0("data no futuro (", x[i], ")"))
    }
  }
}
checar_data("eventDate")
checar_data("dateIdentified")

if ("dateIdentified" %in% names(cat_df)) {
  ev <- suppressWarnings(as.Date(cat_df$eventDate, format = "%Y-%m-%d"))
  di <- suppressWarnings(as.Date(cat_df$dateIdentified, format = "%Y-%m-%d"))
  idx <- which(!is.na(ev) & !is.na(di) & di < ev)
  for (i in idx) registrar(lin[i], "dateIdentified", "ERRO",
                           "identificação anterior à data de coleta")
}

# --- 6. Coordenadas -----------------------------------------------------------
lat_txt <- gsub(",", ".", cat_df$decimalLatitude)
lon_txt <- gsub(",", ".", cat_df$decimalLongitude)
lat <- suppressWarnings(as.numeric(lat_txt))
lon <- suppressWarnings(as.numeric(lon_txt))

casas <- function(x) ifelse(grepl("\\.", x), nchar(sub("^[^.]*\\.", "", x)), 0)

for (i in seq_len(nrow(cat_df))) {
  if (vazio(cat_df$decimalLatitude[i]) || vazio(cat_df$decimalLongitude[i])) next
  if (is.na(lat[i]) || is.na(lon[i])) {
    registrar(lin[i], "decimalLatitude/decimalLongitude", "ERRO",
              "coordenada não numérica (use graus decimais, ex.: -7.123456)")
    next
  }
  if (abs(lat[i]) > 90 || abs(lon[i]) > 180) {
    registrar(lin[i], "decimalLatitude/decimalLongitude", "ERRO",
              "coordenada fora dos limites possíveis")
    next
  }
  if (lat[i] == 0 && lon[i] == 0) {
    registrar(lin[i], "decimalLatitude/decimalLongitude", "ERRO",
              "coordenada 0,0 (provável valor de preenchimento)")
    next
  }
  pais <- tolower(trimws(cat_df$country[i]))
  if (!is.na(pais) && pais %in% c("brasil", "brazil")) {
    if (lon[i] > 0) {
      registrar(lin[i], "decimalLongitude", "ERRO",
                "longitude positiva no Brasil (falta o sinal negativo?)")
    } else if (lat[i] < -34 || lat[i] > 5.5 || lon[i] < -74 || lon[i] > -28.5) {
      registrar(lin[i], "decimalLatitude/decimalLongitude", "ERRO",
                "coordenada fora da área do Brasil (latitude e longitude trocadas?)")
    }
  }
  if (min(casas(lat_txt[i]), casas(lon_txt[i])) < 3) {
    registrar(lin[i], "decimalLatitude/decimalLongitude", "AVISO",
              "menos de 3 casas decimais (precisão > ~100 m); confira a origem da coordenada")
  }
}

if ("geodeticDatum" %in% names(cat_df)) {
  idx <- which(!vazio(cat_df$geodeticDatum) &
               !toupper(gsub("[ -]", "", cat_df$geodeticDatum)) %in% c("WGS84", "SIRGAS2000"))
  for (i in idx) registrar(lin[i], "geodeticDatum", "AVISO",
                           paste0("datum incomum (", cat_df$geodeticDatum[i], "); o padrão é WGS84"))
}

# --- 7. Sexo ------------------------------------------------------------------
sexos_validos <- c("macho", "fêmea", "femea", "indeterminado")
idx <- which(!vazio(cat_df$sex) & !tolower(trimws(cat_df$sex)) %in% sexos_validos)
for (i in idx) registrar(lin[i], "sex", "ERRO",
                         paste0("valor não permitido (", cat_df$sex[i],
                                "); use macho, fêmea ou indeterminado"))

# --- 7b. Idade (ficha de Registro de Espécimes) -------------------------------
if ("lifeStage" %in% names(cat_df)) {
  idades <- c("adulto", "subadulto", "juvenil", "desconhecido")
  idx <- which(!vazio(cat_df$lifeStage) & !tolower(trimws(cat_df$lifeStage)) %in% idades)
  for (i in idx) registrar(lin[i], "lifeStage", "AVISO",
                           paste0("valor fora do padrão (", cat_df$lifeStage[i],
                                  "); use adulto, subadulto, juvenil ou desconhecido"))
}

# --- 7c. Tecidos: recomenda-se ao menos duas amostras por indivíduo ----------
if ("preparations" %in% names(cat_df)) {
  partes <- strsplit(tolower(cat_df$preparations), "\\s*\\|\\s*")
  n_tec <- vapply(partes, function(p) sum(grepl("f[ií]gado|m[uú]sculo|tecido|sangue|cora[cç][aã]o|rim", p)), integer(1))
  idx <- which(!vazio(cat_df$preparations) & n_tec < 2)
  for (i in idx) registrar(lin[i], "preparations", "AVISO",
                           "menos de duas amostras de tecido registradas (recomendam-se duas, de preferência músculo e fígado)")
}

# --- 8. Medidas externas ------------------------------------------------------
medidas <- intersect(c("comprimentoTotal_mm", "comprimentoCauda_mm",
                       "peComGarra_mm", "peSemGarra_mm", "orelha_mm", "massa_g",
                       "antebraco_mm", "tibia_mm", "trago_mm",
                       "mamas_direita", "mamas_esquerda", "numeroEmbrioes"),
                     names(cat_df))
for (col in medidas) {
  x <- cat_df[[col]]
  v <- suppressWarnings(as.numeric(gsub(",", ".", x)))
  idx <- which(!vazio(x) & (is.na(v) | v <= 0))
  for (i in idx) registrar(lin[i], col, "ERRO",
                           paste0("medida não numérica ou não positiva (", x[i], ")"))
}
if (all(c("comprimentoTotal_mm", "comprimentoCauda_mm") %in% names(cat_df))) {
  tot  <- suppressWarnings(as.numeric(gsub(",", ".", cat_df$comprimentoTotal_mm)))
  cau  <- suppressWarnings(as.numeric(gsub(",", ".", cat_df$comprimentoCauda_mm)))
  idx <- which(!is.na(tot) & !is.na(cau) & cau >= tot)
  for (i in idx) registrar(lin[i], "comprimentoCauda_mm", "AVISO",
                           "cauda maior ou igual ao comprimento total; confira se o total inclui a cauda")
}

# --- 9. Nomes contra a lista de referência ------------------------------------
if (!is.na(arq_referencia)) {
  ref <- ler_csv(arq_referencia)
  if (!"scientificName" %in% names(ref)) {
    stop("A lista de referência precisa ter a coluna scientificName.")
  }
  validos <- unique(trimws(ref$scientificName))
  nomes <- trimws(cat_df$scientificName)
  for (i in which(!vazio(nomes))) {
    nm <- gsub("\\s+", " ", nomes[i])
    if (nm %in% validos) next
    # Identificações em nível de gênero ou com qualificador (sp., cf., aff.)
    genero <- strsplit(nm, " ")[[1]][1]
    if (grepl("\\b(sp|cf|aff|gr)\\.", nm) || !grepl(" ", nm)) {
      if (!any(startsWith(validos, paste0(genero, " ")))) {
        registrar(lin[i], "scientificName", "AVISO",
                  paste0("gênero não encontrado na lista de referência (", genero, ")"))
      }
      next
    }
    sugestao <- agrep(nm, validos, max.distance = 0.15, value = TRUE)
    msg <- paste0("nome fora da lista de referência (", nm, ")")
    if (length(sugestao) > 0) msg <- paste0(msg, "; você quis dizer: ",
                                            paste(head(sugestao, 3), collapse = " / "), "?")
    registrar(lin[i], "scientificName", "AVISO", msg)
  }
} else {
  message("Lista de referência não informada: nomes científicos não foram conferidos.")
}

# --- Saída --------------------------------------------------------------------
resultado <- if (length(problemas) > 0) do.call(rbind, problemas) else
  data.frame(linha = integer(), campo = character(), nivel = character(),
             mensagem = character())
resultado <- resultado[order(resultado$linha, resultado$nivel != "ERRO"), ]

saida <- sub("\\.csv$", "_validacao.csv", arq_catalogo, ignore.case = TRUE)
if (saida == arq_catalogo) saida <- paste0(arq_catalogo, "_validacao.csv")
write.csv(resultado, saida, row.names = FALSE, fileEncoding = "UTF-8")

n_erro  <- sum(resultado$nivel == "ERRO")
n_aviso <- sum(resultado$nivel == "AVISO")
cat(sprintf("\nCatálogo: %s (%d registros)\n", arq_catalogo, nrow(cat_df)))
cat(sprintf("Erros: %d   Avisos: %d\n", n_erro, n_aviso))
cat(sprintf("Relatório: %s\n\n", saida))
if (nrow(resultado) > 0) print(resultado, row.names = FALSE, right = FALSE)

quit(status = if (n_erro > 0) 1 else 0)
