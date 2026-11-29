local Tema = {
    fundo      = Color3.fromRGB(255, 248, 242),
    fundoBaixo = Color3.fromRGB(255, 244, 247),
    lateral    = Color3.fromRGB(255, 255, 255),
    painel     = Color3.fromRGB(255, 255, 255),
    painel2    = Color3.fromRGB(250, 246, 255),
    hover      = Color3.fromRGB(243, 236, 254),
    borda      = Color3.fromRGB(240, 230, 248),
    bordaForte = Color3.fromRGB(233, 220, 251),

    rosa       = Color3.fromRGB(236, 72, 153),
    rosaClaro  = Color3.fromRGB(252, 231, 243),
    rosaEscuro = Color3.fromRGB(190, 24, 93),
    lilas      = Color3.fromRGB(139, 92, 246),
    lilasClaro = Color3.fromRGB(240, 233, 255),
    lilasEscuro = Color3.fromRGB(109, 40, 217),

    verde        = Color3.fromRGB(22, 163, 74),
    verdeClaro   = Color3.fromRGB(220, 252, 231),
    amarelo      = Color3.fromRGB(217, 119, 6),
    amareloClaro = Color3.fromRGB(254, 243, 199),
    vermelho     = Color3.fromRGB(225, 29, 72),
    vermelhoClaro = Color3.fromRGB(255, 228, 230),

    texto    = Color3.fromRGB(59, 47, 74),
    suave    = Color3.fromRGB(122, 106, 140),
    apagado  = Color3.fromRGB(176, 164, 190),
    branco   = Color3.fromRGB(255, 255, 255),

    fonte       = Enum.Font.Gotham,
    fonteMedia  = Enum.Font.GothamMedium,
    fonteForte  = Enum.Font.GothamBold,
    fonteTitulo = Enum.Font.FredokaOne,
    fonteMono   = Enum.Font.RobotoMono,

    raio      = 14,
    largura   = 560,
    altura    = 372,
    alturaTopo = 50,
    alturaAbas = 30,
    alturaBarra = 30,
}

Tema.destaque = Tema.lilas

Tema.status = {
    info   = Tema.lilas,
    ok     = Tema.verde,
    aviso  = Tema.amarelo,
    erro   = Tema.vermelho,
    espera = Tema.rosa,
    debug  = Tema.apagado,
}

Tema.icones = {
    info = "", ok = "", aviso = "", erro = "", espera = "", debug = "",
}

return Tema
