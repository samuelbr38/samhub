local Config = {}

Config.VERSAO = "9.5"
Config.PLACE_ADOPT_ME = 920587237

Config.SAMHUB = {
    NOME_JANELA_TRADE    = "TradeApp",
    NOME_PARCEIRO        = "PartnerLabel",
    NOME_OFERTA_PARCEIRO = nil,

    TEXTO_ACEITAR   = { "Accept", "Aceitar" },
    NOMES_ACEITAR   = { "accept" },
    TEXTO_CONFIRMAR = { "Confirm", "Confirmar" },
    NOMES_CONFIRMAR = { "confirm" },
    TEXTO_RECUSAR   = { "Decline", "Recusar", "Cancel", "Cancelar" },
    TEXTO_CONFIRMADO = { "Confirmed!", "Confirmed", "Confirmado!", "Confirmado" },
    ESPERA_CONFIRMAR = 5,
    TIMEOUT_RESULTADO = 120,

    TEXTOS_SUCESSO = { "you traded your home to", "you traded your house to", "trade successful", "trade complete" },
    TEXTO_NICE     = { "Nice!", "Nice", "Okay", "OK", "Yay!" },
    NOMES_RECUSAR   = { "decline", "cancel" },

    PALAVRAS_CAIXA_CORREIO = { "mail", "correio", "trade house", "list for trade" },
    TEXTO_LISTAR_CASA      = { "List for Trade", "Trade House", "Listar para troca", "Anunciar para troca", "Anunciar casa para troca" },
    TEXTO_DESLISTAR        = { "Unlist from Trade", "Unlist", "Remove from Trade", "Remover da troca", "Remover anúncio", "Remover anuncio", "Remover anúncio de troca", "Cancelar anúncio", "Cancelar anuncio", "Parar de anunciar", "Desanunciar", "Remover anúncio da troca", "Retirar anúncio", "Não anunciar para troca", "Remover anúncio para troca" },
    TEXTO_TROCAR_CASA      = { "Change House", "Trocar de casa", "Mudar de casa", "Mudar Casa", "Trocar casa" },
    TEXTO_MENU_CAIXA_EXTRA = { "Throw Party", "Lock Door", "Unlock Door", "Change House", "Dar Festa", "Fazer Festa", "Trancar a Porta", "Destrancar a Porta", "Mudar Casa" },
    CONFIRMAR_LISTAGEM     = { "Yes", "Confirm", "OK", "Okay", "Sim", "Confirmar" },
    TEXTO_MUDAR_PARA_CASA  = { "Go!", "Go", "Move In", "Move Here" },
    PALAVRAS_A_VENDA       = { "unlist", "for trade", "listed", "à venda" },
    PADROES_PLACA_CASA     = { "%s's house", "casa de %s" },
    TECLA_INTERAGIR        = Enum.KeyCode.E,
    TECLA_TROCAR_CASA      = Enum.KeyCode.One,
    DISTANCIA_CAIXA_CORREIO = 60,
    DISTANCIA_PERTO         = 6,
    ESPERA_CAIXA_CORREIO    = 25,
    ESPERA_SAIR_CASA        = 90,
    LER_TIPO_CASA           = true,
    TEMPO_MAX_ANDANDO       = 40,
    DISTANCIA_MAX_ANDAR     = 150,
    CAIXAS                  = {},
    CAIXA_OBJETO            = nil,
    MAX_CANDIDATOS_CAIXA    = 3,

    TEXTOS_AVISO_TRADE = { "be careful when trading", "you may get scammed", "only use the trade menu",
                           "trade seems unbalanced", "seems unbalanced", "real world trading" },
    TEXTO_OKAY         = { "Okay", "OK", "Ok", "Got it", "Entendi", "Next", "Próximo", "Continue", "Continuar" },

    TEXTO_CASH_OUT     = { "Cash Out", "Cash out", "Sacar" },
    TEXTOS_CHEQUE      = { "do not show again", "bank of adopt me", "pay to the order", "playing adopt me" },
    TEXTOS_NAO_MOSTRAR = { "do not show again", "don't show again", "dont show again", "não mostrar" },

    TEXTOS_EVENTO        = { "teleport there now", "is starting soon" },
    TEXTOS_VER_ITENS     = { "access to view your items", "view your items?" },
    TEXTOS_SEMPRE_ESCOLHA = { "always use this choice", "sempre usar esta escolha" },
    TEXTOS_NEGOU_ITENS   = { "automatically deny access", "deny access to view your items" },
    TEXTO_NAO            = { "No", "Não", "Nao" },
    TEXTO_SIM            = { "Yes", "Sim" },

    TEXTO_DONE           = { "Done", "Concluído", "Concluido", "Concluir", "Pronto" },
    TEXTO_PROXIMO        = { "Next", "Próximo", "Proximo" },

    TEXTOS_PEDIDO_TRADE  = { "sent you a trade request", "trade request", "wants to trade" },
    TEXTO_RECUSAR_PEDIDO = { "Decline", "Recusar" },

    PALAVRAS_PEDIDO = { "trade request", "sent you a trade", "trade", "troca", "trocar", "negociar" },

    RECUSAR_OUTROS    = true,
    ACEITAR_PEDIDO    = true,
    VERIFICAR_CASA    = false,
    LISTAR_AO_ATIVAR  = true,
    ANDAR_ATE_CAIXA   = true,
    MINIMIZAR_AUTO    = true,
    POPUPS            = true,
    CONFERIR_VENDA    = true,
    CONFERIR_ENTREGA  = true,
    AUTO_CASH_OUT     = true,
    ANTI_AFK          = true,
    NEGAR_VER_ITENS   = true,
    NEGAR_EVENTO      = true,
    FECHAR_ITEM_RECEBIDO = true,
    URL_MAIN          = "https://raw.githubusercontent.com/samuelbr38/samhub/refs/heads/main/samhub.lua",
    TENTAR_DE_NOVO    = true,
    VOLTAR_SE_CAIR    = true,
    SITE_URL           = "https://hnvlcanhywxsgdoromba.supabase.co",
    SITE_CHAVE_PUBLICA = "sb_publishable_zg-cjy13XFwpmc2muNxFOg_vsM8h7sI",
    PEDIR_LOGIN_SEMPRE = false,
    SITE_LIGADO       = true,
    SITE_AUTO_FILA    = true,
    TEMPO_ESTAVEL     = 1.5,
    DELAY_MIN         = 0.8,
    DELAY_MAX         = 2.5,

    TIMEOUT_CONFIRMAR = 10,

    CONTAINER_CASAS  = nil,
    TAMANHO_MAX_NOME = 35,

    TECLA_MENU        = Enum.KeyCode.RightShift,
    ARQUIVO_HISTORICO = "samhub_historico.json",
    ARQUIVO_AJUSTES   = "samhub_ajustes.json",
    MAX_HISTORICO     = 50,
}

Config.AJUSTES_SALVOS = {
    "RECUSAR_OUTROS", "ACEITAR_PEDIDO", "VERIFICAR_CASA", "LISTAR_AO_ATIVAR",
    "ANDAR_ATE_CAIXA", "CONFERIR_VENDA", "CAIXAS", "CAIXA_OBJETO", "MINIMIZAR_AUTO", "POPUPS",
    "TEMPO_ESTAVEL", "DELAY_MIN", "DELAY_MAX", "CONFERIR_ENTREGA", "AUTO_CASH_OUT", "ANTI_AFK", "SITE_LIGADO", "SITE_AUTO_FILA",
    "NEGAR_VER_ITENS", "NEGAR_EVENTO", "FECHAR_ITEM_RECEBIDO", "TENTAR_DE_NOVO", "VOLTAR_SE_CAIR",
}

Config.PLACEHOLDERS = {
    ["somanycharacters"] = true, ["playername"] = true, ["username"] = true,
    ["name"] = true, ["label"] = true, ["text"] = true, ["player"] = true,
}

Config.TITULOS_LISTA_CASAS = {
    ["my homes"] = true, ["my houses"] = true, ["minhas casas"] = true, ["homes"] = true,
}

Config.PALAVRAS_CASA = { "house", "home", "casa", "mansion", "castle", "apartment", "iglu", "igloo", "farm", "cabin" }

Config.NUNCA_CLICAR = {
    "build", "buy", "comprar", "construir", "robux", "purchase",
    "sell", "vender", "unlist", "paint", "delete", "apagar", "rename",
}

Config.PALAVRAS_PERIGO = { "sell", "vender", "venda por", "delete", "apagar", "robux", "purchase", "buy", "comprar" }

Config.IGNORAR = {
    ["go home"] = true,
    ["teleport home"] = true, ["home button"] = true,
    ["build house"] = true, ["my homes"] = true, ["my houses"] = true, ["minhas casas"] = true,
    ["build"] = true, ["visit"] = true, ["edit"] = true, ["select"] = true, ["equip"] = true,
    ["equipped"] = true, ["sell"] = true, ["trade"] = true, ["for trade"] = true, ["close"] = true,
}

Config.NOMES_GENERICOS = {
    ["home"] = true, ["house"] = true, ["casa"] = true, ["houses"] = true, ["casas"] = true,
    ["my house"] = true, ["my home"] = true,
}

Config.TIPOS = {
    { "tiny home",    "🏠" }, { "mansion",   "🏰" }, { "castle",  "🏯" },
    { "apartment",    "🏢" }, { "iglu",      "❄️" }, { "igloo",   "❄️" },
    { "farm",         "🌾" }, { "wooden",    "🪵" }, { "queenslander", "🏡" },
    { "treehouse",    "🌳" }, { "moon",      "🌙" }, { "ice cream", "🍦" },
    { "toyshop",      "🧸" }, { "ranch",     "🐎" }, { "cottage", "🏡" }, { "gingerbread", "🍪" },
    { "friendly",     "🏡" },
}

Config.Estado = {
    nickAlvo = "",
    userIdAlvo = nil,
    casasSelecionadas = {},
    pausado = false,
    status = "Pronto",
    statusTipo = "info",
    todasAsCasas = {},
}

return Config
