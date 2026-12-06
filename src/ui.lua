return function(App)
    local Config, Tema, Utils, C = App.Config, App.Tema, App.Utils, App.C
    local Scanner, Trade, Mapeador, Historico, Casa = App.Scanner, App.Trade, App.Mapeador, App.Historico, App.Casa
    local Fila, Site = App.Fila, App.Site
    local S, E = Config.SAMHUB, Config.Estado

    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local CoreGui = game:GetService("CoreGui")

    local UI = {}

    local W, H = Tema.largura, Tema.altura
    local TOPO, ABAS, BARRA = Tema.alturaTopo, Tema.alturaAbas, Tema.alturaBarra
    local CINZA_CLARO = Color3.fromRGB(241, 236, 246)

    local function se(condicao, a, b)
        if condicao then return a end
        return b
    end

    local function capitalizar(texto)
        texto = tostring(texto or "")
        return string.upper(string.sub(texto, 1, 1)) .. string.sub(texto, 2)
    end

    local function colocarNaTela(gui)
        if Utils.recursos.gethui then
            local ok, pasta = pcall(gethui)
            if ok and typeof(pasta) == "Instance" then
                gui.Parent = pasta
                return
            end
        end
        if not pcall(function() gui.Parent = CoreGui end) then
            gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
        end
    end

    local function ehToque(input)
        local tipo = input.UserInputType
        return tipo == Enum.UserInputType.MouseButton1 or tipo == Enum.UserInputType.Touch
    end

    local function ehMovimento(input)
        local tipo = input.UserInputType
        return tipo == Enum.UserInputType.MouseMovement or tipo == Enum.UserInputType.Touch
    end

    local function arrastavel(alvo, alca, maid, aoTocar)
        local apertado, moveu, inicioPos, inicioToque = false, false, nil, nil
        alca.InputBegan:Connect(function(input)
            if not ehToque(input) then return end
            apertado, moveu, inicioPos, inicioToque = true, false, alvo.Position, input.Position
            local conexao
            conexao = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    conexao:Disconnect()
                    if apertado and not moveu and aoTocar then aoTocar() end
                    apertado = false
                end
            end)
        end)
        maid:Add(UIS.InputChanged:Connect(function(input)
            if not apertado or not ehMovimento(input) then return end
            local delta = input.Position - inicioToque
            if math.abs(delta.X) + math.abs(delta.Y) > 5 then moveu = true end
            if moveu then
                alvo.Position = UDim2.new(inicioPos.X.Scale, inicioPos.X.Offset + delta.X, inicioPos.Y.Scale, inicioPos.Y.Offset + delta.Y)
            end
        end))
    end

    local function casaMarcada()
        for nome in pairs(E.casasSelecionadas) do return nome end
        return nil
    end

    local function colunas(pg, proporcao)
        local esquerda = C.card({ Parent = pg, Size = UDim2.new(proporcao, -5, 1, 0) })
        local direita = C.card({
            Parent = pg, Position = UDim2.new(proporcao, 5, 0, 0), Size = UDim2.new(1 - proporcao, -5, 1, 0),
        })
        return esquerda, direita
    end

    local function semLista(card)
        local lista = card:FindFirstChildWhichIsA("UIListLayout")
        if lista then lista:Destroy() end
    end

    local function scroll(pai, props)
        local base = {
            Parent = pai, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
            ScrollBarImageColor3 = Tema.lilas, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
        }
        for k, v in pairs(props) do base[k] = v end
        return C.criar("ScrollingFrame", base)
    end

    local function caixaClara(props, filhos)
        local base = { BackgroundColor3 = Tema.painel2 }
        for k, v in pairs(props) do base[k] = v end
        local lista = { C.canto(10) }
        for _, f in ipairs(filhos or {}) do table.insert(lista, f) end
        return C.criar("Frame", base, lista)
    end

    function UI.criar(maid)
        local gui = C.criar("ScreenGui", {
            Name = "SAMHUB_Menu", ResetOnSpawn = false, IgnoreGuiInset = true,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50,
        })
        colocarNaTela(gui)
        maid:Add(gui)

        local moldura = C.criar("Frame", {
            Parent = gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, W, 0, H),
        })
        C.sombra(moldura, UDim2.new(1, 0, 1, 0), UDim2.new(0.5, 0, 0.5, 5), nil, 18)
        local function janelaAberta()
            return moldura.Visible or moldura:GetAttribute("SamhubEscondido") == true
        end
        local janela = C.criar("Frame", {
            Parent = moldura, BackgroundColor3 = Tema.fundo, Size = UDim2.new(1, 0, 1, 0), ZIndex = 1,
        }, { C.canto(18), C.borda(Tema.bordaForte, 1.5, 0) })

        local escala = C.criar("UIScale", { Parent = moldura })
        local escalaBase = 1
        local function ajustarEscala()
            local camera = workspace.CurrentCamera
            if not camera then return end
            local tela = camera.ViewportSize
            escalaBase = math.clamp(math.min((tela.X - 20) / W, (tela.Y - 20) / H), 0.5, 1)
            escala.Scale = escalaBase
        end
        ajustarEscala()
        if workspace.CurrentCamera then
            maid:Add(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarEscala))
        end
        local function pop()
            escala.Scale = escalaBase * 0.94
            C.tween(escala, { Scale = escalaBase }, 0.2)
        end

        local topo = C.criar("Frame", { Parent = janela, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, TOPO) })
        local logo = C.criar("TextButton", {
            Parent = topo, Text = "", AutoButtonColor = false, BackgroundColor3 = Tema.lilas,
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 2), Size = UDim2.new(0, 32, 0, 32),
        }, { C.canto(11) })
        C.gatinho({
            Parent = logo, Tamanho = 20, Cor = Tema.branco, CorOlho = Tema.lilasEscuro,
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 1), ZIndex = 2,
        })
        C.texto({
            Parent = topo, Text = "Samhub", Position = UDim2.new(0, 54, 0, 9), Size = UDim2.new(0, 220, 0, 22),
            Font = Tema.fonteTitulo, TextSize = 20, TextColor3 = Tema.texto,
        })
        C.texto({
            Parent = topo, Text = "entrega automática · v" .. Config.VERSAO, Position = UDim2.new(0, 55, 0, 30),
            Size = UDim2.new(0, 220, 0, 12), TextSize = 10, TextColor3 = Tema.suave,
        })

        local chip = C.criar("Frame", {
            Parent = topo, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -78, 0.5, 2),
            Size = UDim2.new(0, 0, 0, 24), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = CINZA_CLARO,
        }, { C.redondo(), C.padding(0, 11, 0, 23) })
        local pontoChip = C.criar("Frame", {
            Parent = chip, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, -12, 0.5, 0),
            Size = UDim2.new(0, 7, 0, 7), BackgroundColor3 = Tema.suave,
        }, { C.redondo() })
        local textoChip = C.texto({
            Parent = chip, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
            Font = Tema.fonteForte, TextSize = 10, TextColor3 = Tema.suave, Text = "Desligado",
        })
        local botaoMin = C.icone({
            Parent = topo, Texto = "–", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -46, 0.5, 2),
        })
        C.icone({
            Parent = topo, Texto = "×", TextSize = 15, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 2),
            CorHover = Tema.vermelho, OnClick = function() App.fechar() end,
        })
        arrastavel(moldura, topo, maid)

        local ABAS_INFO = {
            { nome = "Entrega" }, { nome = "Fila" }, { nome = "Histórico" }, { nome = "Ajustes" },
            { nome = "Diagnóstico" }, { nome = "Registro" }, { nome = "Site" }, { nome = "Farm" },
        }
        local trilhoAbas = C.criar("Frame", {
            Parent = janela, BackgroundColor3 = Tema.painel, Position = UDim2.new(0, 12, 0, TOPO),
            Size = UDim2.new(1, -24, 0, ABAS),
        }, {
            C.redondo(), C.borda(Tema.borda), C.padding(3, 3, 3, 3),
            C.criar("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 2), VerticalAlignment = Enum.VerticalAlignment.Center,
            }),
        })

        local conteudo = C.criar("Frame", {
            Parent = janela, BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, TOPO + ABAS + 8),
            Size = UDim2.new(1, 0, 1, -(TOPO + ABAS + 8 + BARRA + 14)),
        })

        local itensNav, paginas, aoAbrirAba = {}, {}, {}
        local abaAtual = 1
        local larguraAba = 1 / #ABAS_INFO

        local function irPara(i)
            abaAtual = i
            for j, pg in ipairs(paginas) do pg.Visible = (j == i) end
            for j, botao in ipairs(itensNav) do
                local ativo = j == i
                C.tween(botao, {
                    BackgroundTransparency = se(ativo, 0, 1),
                    TextColor3 = se(ativo, Tema.branco, Tema.suave),
                })
            end
            local pagina = paginas[i]
            if pagina then
                for _, d in ipairs(pagina:GetDescendants()) do
                    if d:IsA("TextLabel") or d:IsA("TextButton") then
                        local alvo = d:GetAttribute("TT0")
                        if alvo == nil then
                            alvo = d.TextTransparency
                            d:SetAttribute("TT0", alvo)
                        end
                        if alvo < 1 then
                            d.TextTransparency = math.min(1, alvo + 0.6)
                            C.tween(d, { TextTransparency = alvo }, 0.18)
                        end
                    end
                end
            end
            if aoAbrirAba[i] then task.spawn(aoAbrirAba[i]) end
        end

        for i, aba in ipairs(ABAS_INFO) do
            local botao = C.criar("TextButton", {
                Parent = trilhoAbas, LayoutOrder = i, Text = aba.nome, AutoButtonColor = false,
                BackgroundColor3 = Tema.lilas, BackgroundTransparency = 1, Size = UDim2.new(larguraAba, -2, 1, 0),
                Font = Tema.fonteMedia, TextSize = se(#ABAS_INFO > 8, 9, se(#ABAS_INFO > 7, 10, 11)), TextColor3 = Tema.suave,
            }, { C.redondo() })
            botao.MouseEnter:Connect(function()
                if abaAtual ~= i and not (UIS.TouchEnabled and not UIS.MouseEnabled) then
                    C.tween(botao, { TextColor3 = Tema.lilasEscuro })
                end
            end)
            botao.MouseLeave:Connect(function()
                if abaAtual ~= i then C.tween(botao, { TextColor3 = Tema.suave }) end
            end)
            botao.MouseButton1Click:Connect(function() irPara(i) end)
            itensNav[i] = botao
            paginas[i] = C.criar("Frame", {
                Parent = conteudo, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), Visible = false,
            }, { C.padding(0, 12, 0, 12) })
        end
        local pgEntrega, pgFila, pgHistorico, pgAjustes, pgDiag, pgRegistro, pgSite, pgFarm = table.unpack(paginas)

        local barra = C.criar("Frame", {
            Parent = janela, BackgroundColor3 = Tema.painel, AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 12, 1, -8), Size = UDim2.new(1, -24, 0, BARRA),
        }, { C.canto(12), C.borda(Tema.borda) })
        local pontoBarra = C.criar("Frame", {
            Parent = barra, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
            Size = UDim2.new(0, 8, 0, 8), BackgroundColor3 = Tema.lilas,
        }, { C.redondo() })
        local textoStatus = C.texto({
            Parent = barra, Position = UDim2.new(0, 28, 0, 0), Size = UDim2.new(1, -40, 1, 0),
            TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, Font = Tema.fonteMedia, TextSize = 10, Text = "",
        })

        local cardComprador, cardCasas = colunas(pgEntrega, 0.45)

        C.cabecalho(cardComprador, 1, nil, "Comprador")
        local caixaNick = C.input({
            Parent = cardComprador, LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 30),
            Placeholder = "username do comprador", Prefixo = "@",
        })

        local buscando = false
        local linhaAtivar = C.linha(cardComprador, 4, 30)
        local botaoAtivar = C.botao({
            Parent = linhaAtivar, Texto = "Ativar", Variante = "primario",
            Size = UDim2.new(0.6, -3, 1, 0), TextSize = 12,
        })
        local renderCasas
        C.botao({
            Parent = linhaAtivar, Texto = "+ Fila", Position = UDim2.new(0.6, 3, 0, 0),
            Size = UDim2.new(0.4, -3, 1, 0), TextSize = 11,
            OnClick = function()
                local ok, msg = Fila.adicionar(caixaNick.Text, casaMarcada())
                if ok then
                    Utils.setStatus("Na fila: " .. #Fila.listar() .. " entrega(s). Marque a próxima casa ou abra a aba Fila", "info")
                    E.casasSelecionadas = {}
                    renderCasas()
                else
                    Utils.setStatus(msg, "aviso")
                end
            end,
        })

        local linhaControle = C.linha(cardComprador, 5, 26)
        local botaoPausa = C.botao({
            Parent = linhaControle, Texto = "Pausar", Size = UDim2.new(0.5, -3, 1, 0), TextSize = 10,
            OnClick = function() Trade.alternarPausa() end,
        })
        C.botao({
            Parent = linhaControle, Texto = "Resetar", Position = UDim2.new(0.5, 3, 0, 0),
            Size = UDim2.new(0.5, -3, 1, 0), TextSize = 10,
            OnClick = function()
                Trade.resetar()
                caixaNick.Text = ""
            end,
        })
        local linhaCasa = C.linha(cardComprador, 6, 26)
        C.botao({
            Parent = linhaCasa, Texto = "📮 À venda", Size = UDim2.new(0.5, -3, 1, 0), TextSize = 10,
            OnClick = function() task.spawn(Casa.listarParaTroca) end,
        })
        C.botao({
            Parent = linhaCasa, Texto = "🔎 Conferir", Position = UDim2.new(0.5, 3, 0, 0),
            Size = UDim2.new(0.5, -3, 1, 0), TextSize = 10,
            OnClick = function() task.spawn(Casa.conferirVenda) end,
        })

        local caixaEscolhida = caixaClara({
            Parent = cardComprador, LayoutOrder = 7, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        }, { C.padding(8, 10, 8, 10) })
        local textoEscolhida = C.texto({
            Parent = caixaEscolhida, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            TextWrapped = true, RichText = true, TextSize = 10, TextColor3 = Tema.suave, Text = "",
        })

        semLista(cardCasas)
        C.cabecalho(cardCasas, 0, nil, "Casas")
        local contador = C.texto({
            Parent = cardCasas, Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right,
            TextSize = 10, TextColor3 = Tema.suave, Text = "", TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local caixaBusca = C.input({
            Parent = cardCasas, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, -86, 0, 26),
            Placeholder = "procurar casa...", Prefixo = "🔍",
        })
        C.botao({
            Parent = cardCasas, Texto = "Escanear", Variante = "lilas",
            Position = UDim2.new(1, -80, 0, 22), Size = UDim2.new(0, 80, 0, 26), TextSize = 10,
            OnClick = function() task.spawn(Scanner.escanear) end,
        })
        local fundoLista = caixaClara({
            Parent = cardCasas, Position = UDim2.new(0, 0, 0, 54), Size = UDim2.new(1, 0, 1, -54),
        })
        local listaCasas = scroll(fundoLista, { Size = UDim2.new(1, 0, 1, 0) })
        C.padding(4).Parent = listaCasas
        C.lista(2).Parent = listaCasas
        local avisoVazio = C.texto({
            Parent = fundoLista, Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center,
            TextColor3 = Tema.suave, TextSize = 10, TextWrapped = true,
            Text = "Abra o MY HOMES no jogo\ne toque em Escanear",
        })

        local function atualizarContador()
            local marcada = casaMarcada()
            contador.Text = se(marcada ~= nil, "1 marcada", #E.todasAsCasas .. " casa(s) · marque 1")
            if marcada then
                textoEscolhida.Text = '🏠 <font color="#3B2F4A"><b>' .. Utils.escaparRich(tostring(marcada)) .. "</b></font>\nvai ser vendida para o @ acima"
            else
                textoEscolhida.Text = "🏠 Nenhuma casa marcada\nescolha uma na lista ao lado"
            end
        end

        local function criarLinhaCasa(casa, ordem)
            local marcada = E.casasSelecionadas[casa.nome] == true
            local linha = C.criar("TextButton", {
                Parent = listaCasas, LayoutOrder = ordem, Text = "", AutoButtonColor = false,
                BackgroundColor3 = se(marcada, Tema.lilasClaro, Tema.painel), BackgroundTransparency = se(marcada, 0, 1),
                Size = UDim2.new(1, 0, 0, 26),
            }, { C.canto(8) })
            local bolinha = C.criar("Frame", {
                Parent = linha, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0),
                Size = UDim2.new(0, 14, 0, 14), BackgroundColor3 = se(marcada, Tema.lilas, Tema.painel),
            }, { C.redondo(), C.borda(se(marcada, Tema.lilas, Tema.apagado)) })
            if marcada then
                C.criar("Frame", {
                    Parent = bolinha, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
                    Size = UDim2.new(0, 6, 0, 6), BackgroundColor3 = Tema.branco,
                }, { C.redondo() })
            end
            local naFila = false
            for _, p in ipairs(Fila.listar()) do
                if p.casa == casa.nome then naFila = true end
            end
            local textoLinha = (casa.icone or "🏠") .. " " .. Utils.escaparRich(casa.nome)
            if naFila then
                textoLinha ..= '  <font size="9" color="#EC4899"><b>na fila</b></font>'
            end
            if casa.detalhe and casa.detalhe ~= "" then
                textoLinha ..= '  <font size="9" color="#9A8AAA">' .. Utils.escaparRich(casa.detalhe) .. "</font>"
            end
            C.texto({
                Parent = linha, Position = UDim2.new(0, 28, 0, 0), Size = UDim2.new(1, -32, 1, 0),
                Text = textoLinha, RichText = true, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd,
                Font = se(marcada, Tema.fonteMedia, Tema.fonte), TextColor3 = Tema.texto,
            })
            linha.MouseButton1Click:Connect(function()
                if Trade.estado() ~= "inativo" then
                    return Utils.setStatus("Desative antes de mudar a casa", "aviso")
                end
                E.casasSelecionadas = se(marcada, {}, { [casa.nome] = true })
                renderCasas()
            end)
        end

        renderCasas = function()
            for _, filho in ipairs(listaCasas:GetChildren()) do
                if filho:IsA("TextButton") then filho:Destroy() end
            end
            local filtro = string.lower(caixaBusca.Text)
            local mostradas = 0
            for i, casa in ipairs(E.todasAsCasas) do
                if filtro == "" or string.find(string.lower(casa.nome), filtro, 1, true) then
                    criarLinhaCasa(casa, i)
                    mostradas += 1
                end
            end
            avisoVazio.Visible = mostradas == 0
            if #E.todasAsCasas > 0 and mostradas == 0 then avisoVazio.Text = "Nenhuma casa com esse nome" end
            atualizarContador()
        end
        caixaBusca:GetPropertyChangedSignal("Text"):Connect(renderCasas)

        botaoAtivar.MouseButton1Click:Connect(function()
            if buscando then return end
            if Trade.estado() ~= "inativo" then return Trade.desativar() end
            if Utils.limpar(caixaNick.Text) == "" then
                return Utils.setStatus("Digite o @username do comprador", "aviso")
            end
            if not casaMarcada() then
                return Utils.setStatus("Marque a casa que vai vender (lista ao lado)", "aviso")
            end
            buscando = true
            botaoAtivar.Text = "Buscando..."
            Trade.ativar(caixaNick.Text, function(achou)
                buscando = false
                Utils.EstadoMudou:Fire()
                if achou and S.LISTAR_AO_ATIVAR then
                    task.wait(0.5)
                    Casa.listarParaTroca()
                end
            end)
        end)

        local cardPedidos, cardControle = colunas(pgFila, 0.6)
        semLista(cardPedidos)
        C.cabecalho(cardPedidos, 0, nil, "Pedidos")
        local contadorFila = C.texto({
            Parent = cardPedidos, Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right,
            TextSize = 10, TextColor3 = Tema.suave, Text = "",
        })
        local fundoFila = caixaClara({
            Parent = cardPedidos, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -22),
        })
        local listaFila = scroll(fundoFila, { Size = UDim2.new(1, 0, 1, 0) })
        C.padding(5).Parent = listaFila
        C.lista(4).Parent = listaFila
        local vazioFila = C.texto({
            Parent = fundoFila, Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center,
            TextSize = 10, TextColor3 = Tema.suave, TextWrapped = true,
            Text = "Fila vazia\n\nNa aba Entrega: digite o @,\nmarque a casa e toque em + Fila",
        })

        local CORES_PEDIDO = {
            esperando = Tema.suave, entregando = Tema.rosa, erro = Tema.vermelho,
            entregue = Tema.verde, pulado = Tema.amarelo,
        }

        C.cabecalho(cardControle, 1, nil, "Controle")
        local textoFila = C.texto({
            Parent = cardControle, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            TextWrapped = true, TextSize = 10, TextColor3 = Tema.suave, Text = "",
        })
        local botaoIniciar = C.botao({
            Parent = cardControle, LayoutOrder = 3, Texto = "Iniciar fila", Variante = "primario",
            Size = UDim2.new(1, 0, 0, 30), TextSize = 11,
            OnClick = function()
                if Fila.rodando() then Fila.parar() else Fila.iniciar() end
            end,
        })
        local linhaFila = C.linha(cardControle, 4, 24)
        C.botao({
            Parent = linhaFila, Texto = "Pular", Size = UDim2.new(0.5, -3, 1, 0), TextSize = 10,
            OnClick = function() Fila.pular() end,
        })
        C.botao({
            Parent = linhaFila, Texto = "Limpar", Position = UDim2.new(0.5, 3, 0, 0), Size = UDim2.new(0.5, -3, 1, 0),
            TextSize = 10, OnClick = function() Fila.limpar() end,
        })
        C.cabecalho(cardControle, 5, nil, "Concluídos")
        local listaFeitos = C.criar("Frame", {
            Parent = cardControle, LayoutOrder = 6, BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        }, { C.lista(3) })

        local function renderFila()
            for _, filho in ipairs(listaFila:GetChildren()) do
                if filho:IsA("Frame") then filho:Destroy() end
            end
            local pedidos = Fila.listar()
            for i, ped in ipairs(pedidos) do
                local cor = CORES_PEDIDO[ped.estado] or Tema.suave
                local linha = C.criar("Frame", {
                    Parent = listaFila, LayoutOrder = i, BackgroundColor3 = Tema.painel,
                    Size = UDim2.new(1, 0, 0, 34),
                }, { C.canto(9), C.borda(Tema.borda) })
                C.criar("Frame", {
                    Parent = linha, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0),
                    Size = UDim2.new(0, 20, 0, 20), BackgroundColor3 = Tema.lilasClaro,
                }, {
                    C.redondo(),
                    C.texto({
                        Text = tostring(i), Size = UDim2.new(1, 0, 1, 0), Font = Tema.fonteForte, TextSize = 9,
                        TextColor3 = Tema.lilasEscuro, TextXAlignment = Enum.TextXAlignment.Center,
                    }),
                })
                C.texto({
                    Parent = linha, Text = "🏠 " .. ped.casa .. (ped.tipo and ("  ·  " .. ped.tipo) or ""),
                    Position = UDim2.new(0, 36, 0, 3), Size = UDim2.new(1, -70, 0, 15), TextSize = 10,
                    Font = Tema.fonteMedia, TextTruncate = Enum.TextTruncate.AtEnd,
                })
                C.texto({
                    Parent = linha, Text = "@" .. ped.nick .. "  ·  " .. capitalizar(ped.estado) .. (ped.detalhe and (" · " .. ped.detalhe) or ""),
                    Position = UDim2.new(0, 36, 0, 18), Size = UDim2.new(1, -70, 0, 12),
                    TextSize = 9, TextColor3 = cor, TextTruncate = Enum.TextTruncate.AtEnd,
                })
                if not (Fila.rodando() and i == 1) then
                    local remover = C.botao({
                        Parent = linha, Texto = "×", Position = UDim2.new(1, -30, 0.5, -11),
                        Size = UDim2.new(0, 22, 0, 22), TextSize = 13,
                        OnClick = function() Fila.remover(i) end,
                    })
                    remover:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
                end
            end
            vazioFila.Visible = #pedidos == 0
            contadorFila.Text = #pedidos .. " pedido(s)"

            for _, filho in ipairs(listaFeitos:GetChildren()) do
                if filho:IsA("TextLabel") then filho:Destroy() end
            end
            for i, f in ipairs(Fila.feitos()) do
                if i > 5 then break end
                C.texto({
                    Parent = listaFeitos, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 12),
                    TextSize = 9, TextColor3 = CORES_PEDIDO[f.estado] or Tema.suave, TextTruncate = Enum.TextTruncate.AtEnd,
                    Text = f.hora .. "  " .. f.casa .. " → @" .. f.nick,
                })
            end

            if Fila.rodando() then
                textoFila.Text = "Rodando: entregando uma por vez"
                botaoIniciar.Text = "Parar fila"
                C.pintar(botaoIniciar, Tema.vermelho)
            else
                textoFila.Text = "Parada"
                botaoIniciar.Text = "Iniciar fila"
                C.pintar(botaoIniciar, Tema.rosa)
            end
        end
        maid:Add(Fila.Mudou:Connect(function()
            renderFila()
            renderCasas()
        end))

        local cardResumo, cardLista = colunas(pgHistorico, 0.32)
        C.cabecalho(cardResumo, 1, nil, "Resumo")
        local CORES_RESULTADO = { finalizado = Tema.verde, recusado = Tema.vermelho, cancelado = Tema.amarelo }
        local numeros = {}
        for i, info in ipairs({ { "finalizado", "finalizados" }, { "recusado", "recusados" }, { "cancelado", "cancelados" } }) do
            local card = caixaClara({ Parent = cardResumo, LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 36) })
            numeros[info[1]] = C.texto({
                Parent = card, Text = "0", Position = UDim2.new(0, 12, 0, 0), Size = UDim2.new(0, 40, 1, 0),
                Font = Tema.fonteTitulo, TextSize = 18, TextColor3 = CORES_RESULTADO[info[1]],
            })
            C.texto({
                Parent = card, Text = info[2], Position = UDim2.new(0, 52, 0, 0), Size = UDim2.new(1, -56, 1, 0),
                TextSize = 10, TextColor3 = Tema.suave,
            })
        end
        C.botao({
            Parent = cardResumo, LayoutOrder = 10, Texto = "Copiar", Size = UDim2.new(1, 0, 0, 24), TextSize = 10,
            OnClick = function()
                local texto = Historico.texto()
                Utils.log("histórico:\n" .. texto, "debug")
                Utils.setStatus(se(Utils.copiar(texto), "Histórico copiado", "Histórico no Registro"), "info")
            end,
        })
        C.botao({
            Parent = cardResumo, LayoutOrder = 11, Texto = "Limpar", Size = UDim2.new(1, 0, 0, 24), TextSize = 10,
            OnClick = function() Historico.limpar() end,
        })

        semLista(cardLista)
        C.cabecalho(cardLista, 0, nil, "Últimos trades")
        local listaHist = scroll(cardLista, { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -22) })
        C.lista(4).Parent = listaHist
        local vazioHist = C.texto({
            Parent = cardLista, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -22),
            TextSize = 10, TextColor3 = Tema.suave,
            TextXAlignment = Enum.TextXAlignment.Center, Text = "Nenhum trade ainda",
        })

        local function renderHistorico()
            for _, filho in ipairs(listaHist:GetChildren()) do
                if filho:IsA("Frame") then filho:Destroy() end
            end
            local cont = { finalizado = 0, recusado = 0, cancelado = 0 }
            for i, r in ipairs(Historico.listar()) do
                cont[r.resultado] = (cont[r.resultado] or 0) + 1
                local cor = CORES_RESULTADO[r.resultado] or Tema.apagado
                local card = caixaClara({ Parent = listaHist, LayoutOrder = i, Size = UDim2.new(1, -5, 0, 34) })
                C.criar("Frame", {
                    Parent = card, BackgroundColor3 = cor, AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.new(0, 7, 0, 7),
                }, { C.redondo() })
                C.texto({
                    Parent = card, Text = "@" .. tostring(r.nick), Position = UDim2.new(0, 24, 0, 3),
                    Size = UDim2.new(1, -116, 0, 15), Font = Tema.fonteMedia, TextTruncate = Enum.TextTruncate.AtEnd,
                })
                C.texto({
                    Parent = card, Text = se(r.detalhe ~= "", r.detalhe, "-"), Position = UDim2.new(0, 24, 0, 18),
                    Size = UDim2.new(1, -116, 0, 12), TextSize = 9, TextColor3 = Tema.suave,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                C.texto({
                    Parent = card, Text = capitalizar(r.resultado), AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, -10, 0, 3), Size = UDim2.new(0, 90, 0, 15), Font = Tema.fonteForte,
                    TextSize = 9, TextColor3 = cor, TextXAlignment = Enum.TextXAlignment.Right,
                })
                C.texto({
                    Parent = card, Text = tostring(r.hora), AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.new(1, -10, 0, 18), Size = UDim2.new(0, 90, 0, 12),
                    TextSize = 9, TextColor3 = Tema.suave, TextXAlignment = Enum.TextXAlignment.Right,
                })
            end
            for chave, rotulo in pairs(numeros) do rotulo.Text = tostring(cont[chave] or 0) end
            vazioHist.Visible = #Historico.listar() == 0
        end
        maid:Add(Historico.Mudou:Connect(renderHistorico))

        local cardTrade, cardTempo = colunas(pgAjustes, 0.56)
        semLista(cardTrade)
        C.cabecalho(cardTrade, 0, nil, "Automação")
        local listaToggles = scroll(cardTrade, { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -22) })
        C.padding(0, 8, 0, 0).Parent = listaToggles
        C.lista(5).Parent = listaToggles
        local function toggle(ordem, chave, texto, descricao)
            C.toggle({
                Parent = listaToggles, LayoutOrder = ordem, Texto = texto, Descricao = descricao, Valor = S[chave],
                OnChange = function(v)
                    S[chave] = v
                    App.salvarAjustes()
                end,
            })
        end
        toggle(2, "ACEITAR_PEDIDO", "Aceitar pedido", "accept no aviso do comprador")
        toggle(3, "LISTAR_AO_ATIVAR", "Pôr à venda ao ativar", "go! + caixa de correio")
        toggle(4, "ANDAR_ATE_CAIXA", "Andar até a caixa", "vai sozinho, longe da porta")
        toggle(5, "CONFERIR_VENDA", "Conferir após listar", "confere a casa marcada")
        toggle(6, "RECUSAR_OUTROS", "Recusar outras pessoas", "desligado: só ignora")
        toggle(7, "VERIFICAR_CASA", "Conferir casa no trade", "só se a casa aparecer")
        toggle(8, "TENTAR_DE_NOVO", "Tentar de novo sozinho", "falhou? tenta mais 1 vez sozinho")
        toggle(9, "VOLTAR_SE_CAIR", "Voltar se o Roblox cair", "reconecta e liga o script de novo")
        toggle(10, "MINIMIZAR_AUTO", "Minimizar ao trabalhar", "o menu sai da frente dos cliques")
        toggle(11, "POPUPS", "Popups ao vivo", "mostra o que ele está fazendo")
        toggle(12, "CONFERIR_ENTREGA", "Conferir após o trade", "a casa sumiu da lista MY HOMES?")
        toggle(13, "AUTO_CASH_OUT", "Cash Out automático", "cheque do banco: marca e saca")
        toggle(14, "ANTI_AFK", "Anti-inatividade", "o jogo não te tira depois de 20 min")
        toggle(15, "NEGAR_VER_ITENS", "Negar 'ver seus itens'", "marca 'sempre' e aperta No")
        toggle(16, "NEGAR_EVENTO", "Negar aviso de evento", "marca 'não mostrar' e aperta No")
        toggle(17, "FECHAR_ITEM_RECEBIDO", "Fechar item recebido", "aperta Done na tela do item")

        C.cabecalho(cardTempo, 1, nil, "Tempo")
        local function stepper(ordem, chave, texto, minimo, maximo, passo)
            C.stepper({
                Parent = cardTempo, LayoutOrder = ordem, Texto = texto, Valor = S[chave],
                Min = minimo, Max = maximo, Passo = passo, Sufixo = "s",
                OnChange = function(v)
                    S[chave] = v
                    App.salvarAjustes()
                end,
            })
        end
        stepper(2, "TEMPO_ESTAVEL", "Oferta parada", 0, 5, 0.5)
        stepper(3, "DELAY_MIN", "Atraso mín.", 0.2, 5, 0.1)
        stepper(4, "DELAY_MAX", "Atraso máx.", 0.2, 8, 0.1)
        C.cabecalho(cardTempo, 5, nil, "Caixa de correio")
        C.botao({
            Parent = cardTempo, LayoutOrder = 6, Texto = "📍 Estou na caixa", Size = UDim2.new(1, 0, 0, 24), TextSize = 10,
            OnClick = function() task.spawn(Casa.salvarPosicaoCaixa) end,
        })
        C.botao({
            Parent = cardTempo, LayoutOrder = 7, Texto = "Esquecer caixa", Size = UDim2.new(1, 0, 0, 24), TextSize = 10,
            OnClick = function() Casa.esquecerCaixas() end,
        })
        C.texto({
            Parent = cardTempo, LayoutOrder = 8, Size = UDim2.new(1, 0, 0, 12), TextSize = 9,
            TextColor3 = se(Utils.temArquivos, Tema.verde, Tema.amarelo),
            Text = se(Utils.temArquivos, "● ajustes salvos em arquivo", "● o executor não salva arquivos"),
        })
        C.texto({
            Parent = cardTempo, LayoutOrder = 9, Size = UDim2.new(1, 0, 0, 12), TextSize = 9,
            TextColor3 = Tema.suave, Text = S.TECLA_MENU.Name .. " ou o gatinho = esconder",
        })

        local cardExec, cardJogo = colunas(pgDiag, 0.5)
        cardExec:FindFirstChildWhichIsA("UIListLayout").Padding = UDim.new(0, 4)
        cardJogo:FindFirstChildWhichIsA("UIListLayout").Padding = UDim.new(0, 4)

        C.cabecalho(cardExec, 1, nil, "Executor")
        local dExecutor = C.info(cardExec, 2, "executor")
        local dVim = C.info(cardExec, 3, "clique virtual")
        local dConexoes = C.info(cardExec, 4, "getconnections")
        local dFire = C.info(cardExec, 5, "firesignal")
        local dArquivos = C.info(cardExec, 6, "arquivos")
        local dMetodo = C.info(cardExec, 7, "último clique")
        local linhaMapa = C.linha(cardExec, 8, 22)
        C.botao({
            Parent = linhaMapa, Texto = "Mapa trade", Size = UDim2.new(0.5, -3, 1, 0), TextSize = 9,
            OnClick = function() Mapeador.mapearTrade() end,
        })
        C.botao({
            Parent = linhaMapa, Texto = "Mapa casas", Position = UDim2.new(0.5, 3, 0, 0), Size = UDim2.new(0.5, -3, 1, 0),
            TextSize = 9, OnClick = function() Mapeador.mapearCasas() end,
        })
        local linhaMapa2 = C.linha(cardExec, 9, 22)
        C.botao({
            Parent = linhaMapa2, Texto = "Mapa caixa", Size = UDim2.new(0.5, -3, 1, 0), TextSize = 9,
            OnClick = function() task.spawn(Casa.mapear) end,
        })
        C.botao({
            Parent = linhaMapa2, Texto = "Mapa tela", Position = UDim2.new(0.5, 3, 0, 0), Size = UDim2.new(0.5, -3, 1, 0),
            TextSize = 9, OnClick = function() Mapeador.mapear() end,
        })
        local linhaBotoes = C.linha(cardExec, 10, 22)
        C.botao({
            Parent = linhaBotoes, Texto = "Botões travados (copiar)", Size = UDim2.new(1, 0, 1, 0), TextSize = 9,
            OnClick = function()
                local texto = Utils.diagnosticoBotoes()
                Utils.log(texto, "info")
                Utils.setStatus(se(Utils.copiar(texto), "Diagnóstico dos botões copiado: me mande", "Diagnóstico dos botões no Registro"), "info")
            end,
        })

        C.cabecalho(cardJogo, 1, nil, "Jogo")
        local dJogo = C.info(cardJogo, 2, "adopt me")
        local dJanela = C.info(cardJogo, 3, "janela de trade")
        local dParceiro = C.info(cardJogo, 4, "parceiro")
        local dAceitar = C.info(cardJogo, 5, "botão accept")
        local dComprador = C.info(cardJogo, 6, "comprador")
        local dPedido = C.info(cardJogo, 7, "pedido de trade")
        local dLista = C.info(cardJogo, 8, "lista my homes")
        local dCaixa = C.info(cardJogo, 9, "caixa de correio")

        local function atualizarDiagnostico(completo)
            local r = Utils.recursos
            dExecutor(Utils.nomeExecutor(), nil)
            dVim(se(r.vim, "sim", "não"), r.vim)
            dConexoes(se(r.getconnections, "sim", "não"), r.getconnections)
            dFire(se(r.firesignal, "sim", "não"), r.firesignal)
            dArquivos(se(r.arquivos, "sim", "não"), r.arquivos)
            dMetodo(Utils.metodoClique or "nenhum", se(Utils.metodoClique ~= nil, true, nil))

            local ehAdopt = game.PlaceId == Config.PLACE_ADOPT_ME
            dJogo(se(ehAdopt, "sim", "não (" .. game.PlaceId .. ")"), ehAdopt)

            local d = Trade.diagnostico()
            if d.janelaAberta then
                dJanela("aberta", true)
                dParceiro(d.parceiro or "?", d.parceiroOk)
                dAceitar(d.botaoAceitar or "não achei", d.botaoAceitar ~= nil)
            else
                dJanela(se(d.appExiste, "fechada", "não encontrada"), se(d.appExiste, nil, false))
                dParceiro("-", nil)
                dAceitar("-", nil)
            end
            if d.comprador then
                dComprador(d.comprador .. se(d.compradorNoServidor, " (aqui)", " (fora)"), d.compradorNoServidor)
            else
                dComprador("não ativado", nil)
            end
            dPedido(se(d.pedidoNaTela, "na tela", "nenhum"), se(d.pedidoNaTela, true, nil))

            if completo then
                local painel = Scanner.acharPainel()
                dLista(se(painel ~= nil, "aberta", "fechada"), se(painel ~= nil, true, nil))
                local c = Casa.diagnostico()
                if c.menuAberto then
                    dCaixa("menu aberto", true)
                elseif c.botaoE then
                    dCaixa("botão E na tela", true)
                elseif c.objeto then
                    dCaixa(string.format("conhecida %.0f studs", c.distanciaObjeto or 0), true)
                elseif c.salva then
                    dCaixa(string.format("aprendida %.0f studs", c.distanciaSalva or 0), true)
                elseif c.placa and c.candidatos > 0 then
                    dCaixa(c.candidatos .. " possível(is)", nil)
                elseif c.placa then
                    dCaixa("toque nela 1 vez", false)
                else
                    dCaixa("casa não achada", false)
                end
            end
        end
        C.botao({
            Parent = cardJogo, LayoutOrder = 10, Texto = "Atualizar", Variante = "lilas",
            Size = UDim2.new(1, 0, 0, 24), TextSize = 10, OnClick = function() atualizarDiagnostico(true) end,
        })

        local rodadaDiag = 0
        aoAbrirAba[5] = function()
            rodadaDiag += 1
            local minha = rodadaDiag
            pcall(atualizarDiagnostico, true)
            while gui.Parent and abaAtual == 5 and rodadaDiag == minha do
                task.wait(1)
                if abaAtual == 5 and rodadaDiag == minha then pcall(atualizarDiagnostico, false) end
            end
        end

        local cardReg = C.card({ Parent = pgRegistro, Lista = false })
        C.cabecalho(cardReg, 0, nil, "Registro")
        C.botao({
            Parent = cardReg, Texto = "Copiar", Position = UDim2.new(1, -130, 0, -3),
            Size = UDim2.new(0, 62, 0, 22), TextSize = 9,
            OnClick = function()
                Utils.setStatus(se(Utils.copiar(Utils.textoRegistro()), "Registro copiado", "Não deu para copiar"), "info")
            end,
        })
        C.botao({
            Parent = cardReg, Texto = "Limpar", Position = UDim2.new(1, -62, 0, -3),
            Size = UDim2.new(0, 62, 0, 22), TextSize = 9,
            OnClick = function()
                table.clear(Utils.registro)
                Utils.RegistroMudou:Fire()
            end,
        })
        local fundoReg = caixaClara({
            Parent = cardReg, Position = UDim2.new(0, 0, 0, 26), Size = UDim2.new(1, 0, 1, -26),
        }, { C.borda(Tema.borda) })
        local listaReg = scroll(fundoReg, { Size = UDim2.new(1, 0, 1, 0) })
        C.padding(6, 8, 6, 8).Parent = listaReg
        C.lista(2).Parent = listaReg

        local registroSujo = true
        local function renderRegistro()
            registroSujo = false
            for _, filho in ipairs(listaReg:GetChildren()) do
                if filho:IsA("TextLabel") then filho:Destroy() end
            end
            for i, r in ipairs(Utils.registro) do
                if i > 80 then break end
                local cor = Tema.status[r.tipo] or Tema.suave
                if r.tipo == "info" then cor = Tema.texto end
                C.texto({
                    Parent = listaReg, LayoutOrder = i, Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    TextWrapped = true, RichText = true, Font = Tema.fonteMono, TextSize = 9, TextColor3 = cor,
                    Text = '<font color="#B0A4BE">' .. r.hora .. "</font> " .. Utils.escaparRich(r.texto),
                })
            end
        end
        maid:Add(Utils.RegistroMudou:Connect(function()
            if abaAtual == 6 then renderRegistro() else registroSujo = true end
        end))
        aoAbrirAba[6] = function()
            if registroSujo then renderRegistro() end
        end

        local cardConta, cardSite = colunas(pgSite, 0.52)
        C.cabecalho(cardConta, 1, nil, "Conta do site")
        local caixaConta = caixaClara({
            Parent = cardConta, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        }, { C.padding(9, 10, 9, 10) })
        local textoConta = C.texto({
            Parent = caixaConta, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            TextWrapped = true, RichText = true, Font = Tema.fonteMedia, TextSize = 10, Text = "",
        })
        local linhaConta = C.linha(cardConta, 3, 28)
        local botaoEntrarSite = C.botao({
            Parent = linhaConta, Texto = "Entrar", Variante = "primario", Size = UDim2.new(0.58, -3, 1, 0), TextSize = 11,
            OnClick = function() UI.mostrarLogin() end,
        })
        C.botao({
            Parent = linhaConta, Texto = "Sair", Position = UDim2.new(0.58, 3, 0, 0), Size = UDim2.new(0.42, -3, 1, 0),
            TextSize = 10, OnClick = function() Site.sair() end,
        })
        C.texto({
            Parent = cardConta, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            TextWrapped = true, TextSize = 9, TextColor3 = Tema.suave,
            Text = "Cada celular entra com uma conta criada no site (configurações > entrega automática). A senha não fica salva aqui.",
        })

        semLista(cardSite)
        C.cabecalho(cardSite, 0, nil, "Pedidos do site")
        local listaAjSite = scroll(cardSite, { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -22) })
        C.padding(0, 8, 0, 0).Parent = listaAjSite
        C.lista(5).Parent = listaAjSite
        local infoSite = C.texto({
            Parent = listaAjSite, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            TextWrapped = true, RichText = true, TextSize = 10, TextColor3 = Tema.suave, Text = "",
        })
        for i, t in ipairs({
            { "SITE_LIGADO", "Buscar pedidos do site", "a cada 30 s a 2 min" },
            { "SITE_AUTO_FILA", "Começar a fila sozinho", "quando chegar casinha nova" },
        }) do
            C.toggle({
                Parent = listaAjSite, LayoutOrder = 1 + i, Texto = t[2], Descricao = t[3], Valor = S[t[1]],
                OnChange = function(v)
                    S[t[1]] = v
                    App.salvarAjustes()
                end,
            })
        end
        C.botao({
            Parent = listaAjSite, LayoutOrder = 10, Texto = "Buscar agora", Size = UDim2.new(1, 0, 0, 24), TextSize = 10,
            OnClick = function() Site.buscarAgora() end,
        })
        C.botao({
            Parent = listaAjSite, LayoutOrder = 11, Texto = "Mandar casinhas pro site", Size = UDim2.new(1, 0, 0, 24), TextSize = 10,
            OnClick = function()
                if #E.todasAsCasas == 0 then
                    Utils.notificar("Abra o MY HOMES no jogo e toque em Escanear (aba Entrega) primeiro.", "aviso")
                else
                    Site.enviarCasas(E.todasAsCasas)
                end
            end,
        })

        local function renderSite()
            local st = Site.estado
            local cor = se(st.logado, "#16A34A", se(st.erro ~= nil, "#E11D48", "#9A8AAA"))
            textoConta.Text = string.format('<font color="%s">%s</font> <b>%s</b>\n<font color="#7A6A8C">%s</font>',
                cor, se(st.logado, "●", "○"), Utils.escaparRich(st.conta or "sem conta"), Utils.escaparRich(st.texto or ""))
            botaoEntrarSite.Text = se(st.logado, "Trocar conta", "Entrar")
            infoSite.Text = string.format("Para esta conta: <b>%d</b> casinha(s)\nÚltima busca: %s\nCasinhas no site: %s",
                st.naFila or 0, Utils.escaparRich(st.ultimaBusca or "-"),
                st.casasEnviadas and string.format("%d (às %s)", st.casasEnviadas.n, st.casasEnviadas.hora) or "escaneie para mandar")
        end
        maid:Add(Site.Mudou:Connect(renderSite))
        renderSite()

        local function criarPaginaPawify(pg, ctl, shim, indice, titulo)
        local cardCats, cardLinhasFarm = colunas(pg, 0.27)
        semLista(cardCats)
        C.cabecalho(cardCats, 0, nil, titulo)
        local botaoFarm = C.botao({
            Parent = cardCats, Position = UDim2.new(0, 0, 0, 22), Texto = "Ligar " .. titulo, Variante = "primario",
            Size = UDim2.new(1, 0, 0, 26), TextSize = 10,
            OnClick = function()
                if ctl.estado == "ligado" then ctl.parar() else ctl.carregar() end
            end,
        })
        local textoEstadoFarm = C.texto({
            Parent = cardCats, Position = UDim2.new(0, 0, 0, 52), Size = UDim2.new(1, 0, 0, 30),
            TextWrapped = true, TextSize = 9, TextColor3 = Tema.suave, TextYAlignment = Enum.TextYAlignment.Top, Text = "",
        })
        local listaCats = scroll(cardCats, { Position = UDim2.new(0, 0, 0, 84), Size = UDim2.new(1, 0, 1, -84) })
        C.padding(0, 4, 0, 0).Parent = listaCats
        C.lista(3).Parent = listaCats

        semLista(cardLinhasFarm)
        local tituloFarm = C.cabecalho(cardLinhasFarm, 0, nil, titulo)
        local tituloFarmTexto = tituloFarm:FindFirstChildWhichIsA("TextLabel")
        local rolagemFarm = scroll(cardLinhasFarm, { Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -22) })
        C.padding(0, 8, 0, 0).Parent = rolagemFarm
        C.lista(5).Parent = rolagemFarm

        local linhasFarm, abaDesenhada, contagemDesenhada = {}, nil, -1

        local fundoFarm = C.criar("Frame", {
            Parent = gui, Name = "FarmPicker" .. titulo, BackgroundColor3 = Tema.texto, BackgroundTransparency = 0.45,
            Size = UDim2.new(1, 0, 1, 0), ZIndex = 45, Visible = false, Active = true,
        })
        local cartaoFarm = C.criar("Frame", {
            Parent = fundoFarm, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 300, 0, 300), BackgroundColor3 = Tema.fundo, ZIndex = 46,
        }, { C.canto(16), C.borda(Tema.bordaForte, 1.5, 0), C.padding(12, 14, 12, 14) })
        local escalaFarm = C.criar("UIScale", { Parent = cartaoFarm })
        local tituloPicker = C.texto({
            Parent = cartaoFarm, Size = UDim2.new(1, 0, 0, 18), Font = Tema.fonteForte, TextSize = 12,
            TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 47, Text = "",
        })
        local buscaPicker = C.input({
            Parent = cartaoFarm, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 0, 24), Placeholder = "buscar...",
        })
        buscaPicker.ZIndex = 47
        local listaPicker = scroll(cartaoFarm, { Position = UDim2.new(0, 0, 0, 52), Size = UDim2.new(1, 0, 1, -86), ZIndex = 47 })
        C.lista(3).Parent = listaPicker
        local textoPopup = C.texto({
            Parent = cartaoFarm, Position = UDim2.new(0, 0, 0, 22), Size = UDim2.new(1, 0, 1, -62), TextWrapped = true,
            TextYAlignment = Enum.TextYAlignment.Top, TextSize = 11, ZIndex = 47, Visible = false, Text = "",
        })
        local rodapePicker = C.criar("Frame", {
            Parent = cartaoFarm, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
            Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 47,
        }, { C.criar("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
        local function fecharPicker() fundoFarm.Visible = false end
        local function botaoRodape(texto, ordem, fn, variante)
            local b = C.botao({
                Parent = rodapePicker, LayoutOrder = ordem, Texto = texto, Variante = variante, Size = UDim2.new(0, 110, 1, 0),
                TextSize = 10, OnClick = fn,
            })
            b.ZIndex = 48
            return b
        end
        local function limparRodape()
            for _, f in ipairs(rodapePicker:GetChildren()) do if f:IsA("TextButton") then f:Destroy() end end
        end
        local function ajustarEscalaFarm()
            local camera = workspace.CurrentCamera
            local tela = camera and camera.ViewportSize or Vector2.new(800, 600)
            escalaFarm.Scale = math.clamp(math.min((tela.X - 20) / 300, (tela.Y - 20) / 300), 0.6, 1)
        end
        ajustarEscalaFarm()

        local conBusca
        local function abrirEscolha(e)
            limparRodape()
            textoPopup.Visible = false
            buscaPicker.Visible, listaPicker.Visible = true, true
            tituloPicker.Text = e.nome
            buscaPicker.Text = ""
            local function desenhar()
                for _, f in ipairs(listaPicker:GetChildren()) do if f:IsA("TextButton") then f:Destroy() end end
                local filtro = string.lower(Utils.limpar(buscaPicker.Text))
                local escolhidos = {}
                for _, v in ipairs(e.value or {}) do escolhidos[v] = true end
                local n = 0
                for i, opcao in ipairs(e.opcoes or {}) do
                    if filtro == "" or string.find(string.lower(tostring(opcao)), filtro, 1, true) then
                        n = n + 1
                        if n > 250 then break end
                        local marcado = escolhidos[opcao]
                        local b = C.botao({
                            Parent = listaPicker, LayoutOrder = i, Texto = se(marcado, "✓ ", "") .. tostring(opcao),
                            Variante = se(marcado, "primario", "secundario"), Size = UDim2.new(1, -4, 0, 24), TextSize = 10,
                            OnClick = function()
                                if e.multiplo then
                                    local nova, achou = {}, false
                                    for _, v in ipairs(e.value or {}) do
                                        if v == opcao then achou = true else table.insert(nova, v) end
                                    end
                                    if not achou then table.insert(nova, opcao) end
                                    e:Set(nova)
                                    desenhar()
                                else
                                    e:Set({ opcao })
                                    fecharPicker()
                                end
                            end,
                        })
                        b.ZIndex = 48
                    end
                end
            end
            if conBusca then conBusca:Disconnect() end
            conBusca = buscaPicker:GetPropertyChangedSignal("Text"):Connect(desenhar)
            botaoRodape("Fechar", 1, fecharPicker, "primario")
            if e.multiplo then botaoRodape("Limpar", 0, function() e:Set({}) desenhar() end) end
            desenhar()
            ajustarEscalaFarm()
            fundoFarm.Visible = true
        end

        maid:Add(shim.Popup:Connect(function(p)
            limparRodape()
            buscaPicker.Visible, listaPicker.Visible = false, false
            textoPopup.Visible = true
            tituloPicker.Text = tostring(p.title or "")
            textoPopup.Text = tostring(p.content or "")
            for i, op in ipairs(p.options or {}) do
                botaoRodape(tostring(op.text or "OK"), i, function()
                    fecharPicker()
                    if op.callback then task.spawn(op.callback) end
                end, se(i == #p.options, "primario", "secundario"))
            end
            ajustarEscalaFarm()
            fundoFarm.Visible = true
        end))
        maid:Add(shim.Aviso:Connect(function(titulo, texto)
            Utils.notificar(titulo .. ": " .. texto, "info")
        end))

        local function textoValor(e)
            if e.__type == "Stat" then
                local v = e.value
                if type(v) == "number" then v = string.format("%d", math.floor(v + 0.5)) end
                return (e.prefixo or "") .. tostring(v) .. (e.sufixo or "")
            end
            return string.format("%d%%", math.floor(((e.value - e.min) / math.max(1e-9, e.max - e.min)) * 100 + 0.5))
        end

        local function construirLinha(e, ordem)
            local tipo = e.__type
            if tipo == "Section" then
                local linha = C.linha(rolagemFarm, ordem, 20)
                local b = C.criar("TextButton", {
                    Parent = linha, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Tema.painel2, AutoButtonColor = false,
                    Text = tostring(e.title and e.title.Text or e.nome), Font = Tema.fonteForte, TextSize = 10,
                    TextColor3 = Tema.lilasEscuro, TextXAlignment = Enum.TextXAlignment.Left,
                }, { C.canto(8), C.padding(0, 8, 0, 8) })
                b.MouseButton1Click:Connect(function()
                    if e.alternar then pcall(e.alternar) end
                end)
                return linha
            elseif tipo == "Text" then
                local linha = C.criar("Frame", {
                    Parent = rolagemFarm, LayoutOrder = ordem, BackgroundColor3 = Tema.painel2,
                    Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                }, { C.canto(8), C.padding(6, 8, 6, 8), C.lista(2) })
                C.texto({
                    Parent = linha, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    Text = tostring(e.nome), Font = Tema.fonteForte, TextSize = 10, TextWrapped = true,
                })
                C.texto({
                    Parent = linha, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    Text = tostring(e.texto or ""), TextSize = 9, TextColor3 = Tema.suave, TextWrapped = true,
                })
                return linha
            elseif tipo == "Toggle" then
                local linha = C.toggle({
                    Parent = rolagemFarm, LayoutOrder = ordem, Texto = e.nome, Descricao = e.descricao, Valor = e.value,
                    OnChange = function(v) e:Set(v) end,
                })
                return linha
            elseif tipo == "Button" then
                return C.botao({
                    Parent = rolagemFarm, LayoutOrder = ordem, Texto = e.nome, Size = UDim2.new(1, 0, 0, 26), TextSize = 10,
                    OnClick = function() if e.callback then task.spawn(e.callback) end end,
                })
            elseif tipo == "Input" then
                local linha = C.criar("Frame", {
                    Parent = rolagemFarm, LayoutOrder = ordem, BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                }, { C.lista(2) })
                C.texto({
                    Parent = linha, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 14), Text = e.nome, Font = Tema.fonteMedia,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local caixa = C.input({
                    Parent = linha, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 26), Placeholder = e.placeholder,
                })
                caixa.Text = e.value
                caixa.FocusLost:Connect(function()
                    if caixa.Text ~= e.value then e:Set(caixa.Text) end
                end)
                e.caixaAtual = caixa
                return linha
            elseif tipo == "Slider" then
                local linha = C.linha(rolagemFarm, ordem, 24)
                C.texto({ Parent = linha, Text = e.nome, Size = UDim2.new(1, -110, 1, 0), Font = Tema.fonteMedia, TextTruncate = Enum.TextTruncate.AtEnd })
                local caixa = C.criar("Frame", {
                    Parent = linha, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
                    Size = UDim2.new(0, 104, 0, 22), BackgroundColor3 = Tema.painel2,
                }, { C.redondo(), C.borda(Tema.bordaForte) })
                local passo = e.passo
                local casas = se(passo >= 1, 0, se(passo >= 0.1, 1, 2))
                C.texto({
                    Parent = caixa, Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center,
                    Font = Tema.fonteMedia, TextSize = 10,
                    Text = string.format("%." .. casas .. "f%s", e.value, e.sufixo or ""),
                })
                for _, info in ipairs({ { "–", -passo, UDim2.new(0, 0, 0, 0) }, { "+", passo, UDim2.new(1, -24, 0, 0) } }) do
                    local b = C.criar("TextButton", {
                        Parent = caixa, Text = info[1], Position = info[3], Size = UDim2.new(0, 24, 1, 0),
                        BackgroundTransparency = 1, Font = Tema.fonteForte, TextSize = 13, TextColor3 = Tema.lilas,
                    })
                    b.MouseButton1Click:Connect(function() e:Set(e.value + info[2]) end)
                end
                return linha
            elseif tipo == "Dropdown" then
                local linha = C.criar("Frame", {
                    Parent = rolagemFarm, LayoutOrder = ordem, BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                }, { C.lista(2) })
                C.texto({
                    Parent = linha, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 14), Text = e.nome, Font = Tema.fonteMedia,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                })
                local atual = table.concat(e.value or {}, ", ")
                if atual == "" then atual = "(nenhum)" end
                C.botao({
                    Parent = linha, LayoutOrder = 2, Texto = atual .. "  ▾", Size = UDim2.new(1, 0, 0, 24), TextSize = 10,
                    OnClick = function() abrirEscolha(e) end,
                })
                return linha
            else
                local linha = C.linha(rolagemFarm, ordem, 18)
                C.texto({ Parent = linha, Text = e.nome, Size = UDim2.new(0.6, 0, 1, 0), TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd })
                C.texto({
                    Parent = linha, Text = textoValor(e), Position = UDim2.new(0.6, 0, 0, 0), Size = UDim2.new(0.4, 0, 1, 0),
                    TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Tema.suave,
                })
                return linha
            end
        end

        local function desenharCategorias()
            for _, f in ipairs(listaCats:GetChildren()) do if f:IsA("TextButton") then f:Destroy() end end
            for i, aba in ipairs(shim.ordem) do
                local ativa = shim.selecionada == aba
                C.botao({
                    Parent = listaCats, LayoutOrder = i, Texto = aba.nome, Variante = se(ativa, "primario", "secundario"),
                    Size = UDim2.new(1, -2, 0, 22), TextSize = 10,
                    OnClick = function() aba:Select() end,
                })
            end
        end

        local farmSujo = true
        local function desenharFarm()
            farmSujo = false
            local aba = shim.selecionada or shim.ordem[1]
            if aba and shim.selecionada == nil then shim.selecionada = aba end
            for _, linha in ipairs(linhasFarm) do
                if linha.frame then linha.frame:Destroy() end
                if linha.raw then linha.raw.ouvintes = {} end
            end
            linhasFarm = {}
            abaDesenhada = aba
            contagemDesenhada = aba and #aba.elementos or -1
            desenharCategorias()
            if not aba then
                tituloFarmTexto.Text = titulo
                return
            end
            tituloFarmTexto.Text = aba.nome
            for i, e in ipairs(aba.elementos) do
                local frame = construirLinha(e, i)
                frame.Visible = e.main.Visible
                local linha = { raw = e, frame = frame, ordem = i }
                table.insert(e.ouvintes, function()
                    linha.mexeu = true
                    farmSujo = true
                end)
                table.insert(linhasFarm, linha)
            end
        end

        local function sincronizarFarm()
            local aba = shim.selecionada or shim.ordem[1]
            if aba ~= abaDesenhada or (aba and #aba.elementos ~= contagemDesenhada) then
                return desenharFarm()
            end
            for i, linha in ipairs(linhasFarm) do
                local e = linha.raw
                if linha.mexeu then
                    linha.mexeu = false
                    local foco = e.caixaAtual and e.caixaAtual.Parent and e.caixaAtual:IsFocused()
                    if not foco then
                        if linha.frame then linha.frame:Destroy() end
                        linha.frame = construirLinha(e, linha.ordem)
                    end
                end
                if linha.frame then linha.frame.Visible = e.main.Visible end
            end
            farmSujo = false
        end

        local function renderEstadoFarm()
            local st = ctl.estado
            botaoFarm.Text = se(st == "ligado", "Parar " .. titulo, se(st == "carregando", "Carregando...", "Ligar " .. titulo))
            if st == "erro" then
                textoEstadoFarm.Text = tostring(ctl.erro)
            elseif st == "ligado" then
                textoEstadoFarm.Text = titulo .. " rodando"
            elseif st == "carregando" then
                textoEstadoFarm.Text = "baixando e iniciando..."
            else
                textoEstadoFarm.Text = "Toque para baixar e ligar"
            end
        end
        maid:Add(ctl.Mudou:Connect(renderEstadoFarm))
        renderEstadoFarm()
        maid:Add(shim.Mudou:Connect(function() farmSujo = true end))
        aoAbrirAba[indice] = function()
            desenharFarm()
            while gui.Parent and abaAtual == indice do
                if farmSujo then pcall(sincronizarFarm) end
                task.wait(0.4)
            end
        end
        end

        criarPaginaPawify(pgFarm, App.Pawify.autofarm, App.FarmShim, 8, "AutoFarm")

        local login = C.criar("Frame", {
            Parent = gui, Name = "Login", BackgroundColor3 = Tema.texto, BackgroundTransparency = 0.08,
            Size = UDim2.new(1, 0, 1, 0), ZIndex = 40, Visible = false, Active = true,
        })
        local cartaoLogin = C.criar("Frame", {
            Parent = login, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(0, 290, 0, 272), BackgroundColor3 = Tema.fundo, ZIndex = 41,
        }, { C.canto(18), C.borda(Tema.bordaForte, 1.5, 0), C.padding(18, 20, 16, 20) })
        local escalaLogin = C.criar("UIScale", { Parent = cartaoLogin })
        local function escalarLogin()
            local camera = workspace.CurrentCamera
            local tela = camera and camera.ViewportSize or Vector2.new(800, 600)
            escalaLogin.Scale = math.clamp(math.min((tela.X - 20) / 290, (tela.Y - 20) / 272), 0.6, 1)
        end
        escalarLogin()
        if workspace.CurrentCamera then
            maid:Add(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(escalarLogin))
        end

        local logoLogin = C.criar("Frame", {
            Parent = cartaoLogin, BackgroundColor3 = Tema.lilas, Size = UDim2.new(0, 36, 0, 36), ZIndex = 42,
        }, { C.canto(12) })
        C.gatinho({
            Parent = logoLogin, Tamanho = 22, Cor = Tema.branco, CorOlho = Tema.lilasEscuro,
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 1), ZIndex = 43,
        })
        C.texto({
            Parent = cartaoLogin, Text = "Samhub", Position = UDim2.new(0, 46, 0, 0), Size = UDim2.new(1, -46, 0, 22),
            Font = Tema.fonteTitulo, TextSize = 19, ZIndex = 42,
        })
        C.texto({
            Parent = cartaoLogin, Text = "entre com a sua conta · v" .. Config.VERSAO, Position = UDim2.new(0, 47, 0, 21),
            Size = UDim2.new(1, -46, 0, 14), TextSize = 10, TextColor3 = Tema.suave, ZIndex = 42,
        })

        local function rotuloLogin(texto, y)
            C.texto({
                Parent = cartaoLogin, Text = texto, Position = UDim2.new(0, 2, 0, y), Size = UDim2.new(1, 0, 0, 12),
                Font = Tema.fonteForte, TextSize = 10, TextColor3 = Tema.suave, ZIndex = 42,
            })
        end
        rotuloLogin("Usuário", 50)
        local campoUsuario = C.input({
            Parent = cartaoLogin, Position = UDim2.new(0, 0, 0, 65), Size = UDim2.new(1, 0, 0, 30),
            Placeholder = "ex.: celular1", Prefixo = "@",
        })
        rotuloLogin("Senha", 103)
        local campoSenha = C.inputSenha({
            Parent = cartaoLogin, Position = UDim2.new(0, 0, 0, 118), Size = UDim2.new(1, 0, 0, 30),
            Placeholder = "sua senha", Prefixo = "#",
        })
        for _, o in ipairs({ campoUsuario, campoSenha }) do
            o.ZIndex = 42
            for _, d in ipairs(o:GetDescendants()) do
                if d:IsA("GuiObject") then d.ZIndex = 43 end
            end
        end
        local avisoLogin = C.texto({
            Parent = cartaoLogin, Text = "", Position = UDim2.new(0, 0, 0, 154), Size = UDim2.new(1, 0, 0, 26),
            TextSize = 9, TextColor3 = Tema.vermelho, TextWrapped = true, ZIndex = 42,
            TextYAlignment = Enum.TextYAlignment.Top,
        })
        local botaoEntrar = C.botao({
            Parent = cartaoLogin, Texto = "Entrar", Variante = "primario", Position = UDim2.new(0, 0, 0, 184),
            Size = UDim2.new(1, 0, 0, 32), TextSize = 12,
        })
        botaoEntrar.ZIndex = 42
        local semSite = C.criar("TextButton", {
            Parent = cartaoLogin, Text = "fechar o SAMHUB", Position = UDim2.new(0, 0, 0, 222), Size = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1, Font = Tema.fonteMedia, TextSize = 10, TextColor3 = Tema.lilas, ZIndex = 42,
        })

        local entrando = false
        local function esconderLogin()
            login:SetAttribute("SamhubEscondido", nil)
            login.Visible = false
            campoSenha.Text = ""
        end
        function UI.mostrarLogin(msg)
            if not Site.configurado() then return end
            avisoLogin.Text = msg or ""
            avisoLogin.TextColor3 = Tema.vermelho
            if campoUsuario.Text == "" and Site.estado.conta then campoUsuario.Text = Site.estado.conta end
            login:SetAttribute("SamhubEscondido", nil)
            login.Visible = true
            escalarLogin()
            local alvo = escalaLogin.Scale
            escalaLogin.Scale = alvo * 0.94
            C.tween(escalaLogin, { Scale = alvo }, 0.18)
        end

        local function entrar()
            if entrando then return end
            entrando = true
            botaoEntrar.Text = "Entrando..."
            avisoLogin.TextColor3 = Tema.suave
            avisoLogin.Text = "conferindo..."
            task.spawn(function()
                local ok, msg = Site.entrar(campoUsuario.Text, campoSenha.Text)
                entrando = false
                botaoEntrar.Text = "Entrar"
                if ok then
                    esconderLogin()
                else
                    campoSenha.Text = ""
                    avisoLogin.TextColor3 = Tema.vermelho
                    avisoLogin.Text = tostring(msg)
                end
            end)
        end
        botaoEntrar.MouseButton1Click:Connect(entrar)
        campoSenha.FocusLost:Connect(function(enter) if enter then entrar() end end)
        campoUsuario.FocusLost:Connect(function(enter) if enter then campoSenha:CaptureFocus() end end)
        semSite.MouseButton1Click:Connect(function() App.fechar() end)
        maid:Add(Site.Mudou:Connect(function()
            if Site.estado.liberado then
                if login.Visible then esconderLogin() end
            elseif login.Visible and not entrando then
                avisoLogin.TextColor3 = Tema.suave
                avisoLogin.Text = Site.estado.texto or ""
            end
        end))
        if Site.configurado() and not Site.estado.liberado then
            UI.mostrarLogin(Site.estado.texto ~= "não entrou" and Site.estado.texto or nil)
        end
        maid:Add(Site.PedirLogin:Connect(function() UI.mostrarLogin() end))

        local vezStatus = 0
        local function mostrarStatus(texto, tipo)
            vezStatus += 1
            local minha = vezStatus
            local cor = Tema.status[tipo] or Tema.lilas
            textoStatus.Text = tostring(texto or "")
            textoStatus.TextColor3 = se(tipo == "erro" or tipo == "aviso", cor, Tema.texto)
            pontoBarra.BackgroundColor3 = cor
            C.tween(pontoBarra, { BackgroundTransparency = 0 }, 0.1)
            if tipo == "espera" then
                task.spawn(function()
                    local aceso = true
                    while vezStatus == minha and gui.Parent do
                        aceso = not aceso
                        C.tween(pontoBarra, { BackgroundTransparency = se(aceso, 0, 0.75) }, 0.35)
                        task.wait(0.5)
                    end
                end)
            end
        end
        maid:Add(Utils.StatusMudou:Connect(function(texto, tipo)
            mostrarStatus(texto, tipo)
            if tipo == "ok" or tipo == "erro" then C.toast(gui, texto, tipo) end
        end))
        maid:Add(Utils.Notificou:Connect(function(texto, tipo)
            if S.POPUPS or janelaAberta() then C.toast(gui, texto, tipo) end
        end))

        local ESTADOS = {
            ativo = { "Ligado", Tema.verde, Tema.verdeClaro },
            pausado = { "Pausado", Tema.amarelo, Tema.amareloClaro },
            inativo = { "Desligado", Tema.suave, CINZA_CLARO },
        }
        local function atualizarEstado()
            local estado = Trade.estado()
            local info = ESTADOS[estado] or ESTADOS.inativo
            textoChip.Text = info[1]
            textoChip.TextColor3 = info[2]
            pontoChip.BackgroundColor3 = info[2]
            C.tween(chip, { BackgroundColor3 = info[3] })
            if not buscando then
                botaoAtivar.Text = se(estado == "inativo", "Ativar", "Desativar")
                C.pintar(botaoAtivar, se(estado == "inativo", Tema.rosa, Tema.vermelho))
            end
            botaoPausa.Text = se(estado == "pausado", "Continuar", "Pausar")
            caixaNick.TextEditable = estado == "inativo"
            caixaNick.TextColor3 = se(estado == "inativo", Tema.texto, Tema.suave)
            renderCasas()
        end
        maid:Add(Utils.EstadoMudou:Connect(atualizarEstado))

        local bolha = C.criar("TextButton", {
            Parent = gui, Name = "Bolha", Text = "", AutoButtonColor = false, Visible = false,
            BackgroundColor3 = Tema.painel, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 40, 0.5, 0), Size = UDim2.new(0, 48, 0, 48),
        }, { C.redondo(), C.borda(Tema.lilas, 2, 0) })
        C.gatinho({
            Parent = bolha, Tamanho = 26, Cor = Tema.lilas, CorOlho = Tema.branco,
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 1), ZIndex = 2,
        })
        local anel = C.criar("Frame", {
            Parent = bolha, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0),
            Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 0,
        }, { C.redondo(), C.borda(Tema.rosa, 2, 1) })
        local contornoAnel = anel:FindFirstChildOfClass("UIStroke")
        local respirando = false
        local function respirar(ligar)
            if ligar == respirando then return end
            respirando = ligar
            if not ligar then return end
            task.spawn(function()
                while respirando and bolha.Parent do
                    anel.Size = UDim2.new(1, 0, 1, 0)
                    contornoAnel.Transparency = 0.2
                    C.tween(anel, { Size = UDim2.new(1, 18, 1, 18) }, 0.9)
                    C.tween(contornoAnel, { Transparency = 1 }, 0.9)
                    task.wait(1.1)
                end
                contornoAnel.Transparency = 1
            end)
        end
        maid:Add(Utils.StatusMudou:Connect(function(_, tipo) respirar(tipo == "espera") end))
        local pontinho = C.criar("Frame", {
            Parent = bolha, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.86, 0, 0.14, 0),
            Size = UDim2.new(0, 12, 0, 12), BackgroundColor3 = Tema.suave, ZIndex = 5,
        }, { C.redondo(), C.criar("UIStroke", { Color = Tema.branco, Thickness = 2 }) })
        local function pintarPontinho()
            pontinho.BackgroundColor3 = (ESTADOS[Trade.estado()] or ESTADOS.inativo)[2]
        end
        pintarPontinho()
        maid:Add(Utils.EstadoMudou:Connect(pintarPontinho))

        local function definirVisivel(obj, valor)
            if not obj then return end
            obj:SetAttribute("SamhubEscondido", nil)
            obj.Visible = valor
        end

        local hudRef
        local function mostrarJanela()
            definirVisivel(bolha, false)
            definirVisivel(moldura, true)
            definirVisivel(hudRef, false)
            pop()
        end
        local function mostrarBolha()
            definirVisivel(moldura, false)
            definirVisivel(bolha, true)
        end
        arrastavel(bolha, bolha, maid, mostrarJanela)
        botaoMin.MouseButton1Click:Connect(mostrarBolha)
        logo.MouseButton1Click:Connect(mostrarBolha)

        maid:Add(UIS.InputBegan:Connect(function(input, processado)
            if not processado and input.KeyCode == S.TECLA_MENU then
                if janelaAberta() then mostrarBolha() else mostrarJanela() end
            end
        end))

        local hud = C.criar("Frame", {
            Parent = gui, Name = "Hud", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 46),
            Size = UDim2.new(0, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Tema.painel,
            Visible = false,
        }, { C.redondo(), C.padding(0, 14, 0, 26), C.borda(Tema.bordaForte) })
        local pontoHud = C.criar("Frame", {
            Parent = hud, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -15, 0.5, 0),
            Size = UDim2.new(0, 7, 0, 7), BackgroundColor3 = Tema.rosa,
        }, { C.redondo() })
        local textoHud = C.texto({
            Parent = hud, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
            Font = Tema.fonteMedia, TextSize = 10,
        })
        local contadorHud = 0
        local function mostrarHud(texto, tipo)
            if not S.POPUPS or janelaAberta() then
                definirVisivel(hud, false)
                return
            end
            if #texto > 70 then texto = string.sub(texto, 1, 67) .. "..." end
            contadorHud += 1
            local meu = contadorHud
            local cor = Tema.status[tipo] or Tema.lilas
            textoHud.Text = texto
            textoHud.TextColor3 = se(tipo == "espera" or tipo == "info", Tema.texto, cor)
            pontoHud.BackgroundColor3 = cor
            definirVisivel(hud, true)
            task.spawn(function()
                local aceso = true
                while contadorHud == meu and tipo == "espera" and hud.Visible do
                    aceso = not aceso
                    pontoHud.BackgroundTransparency = se(aceso, 0, 0.7)
                    task.wait(0.45)
                end
                pontoHud.BackgroundTransparency = 0
            end)
            task.delay(se(tipo == "espera", 12, 5), function()
                if contadorHud == meu then definirVisivel(hud, false) end
            end)
        end
        hudRef = hud
        maid:Add(Utils.StatusMudou:Connect(mostrarHud))

        maid:Add(Utils.Trabalho:Connect(function()
            local telaLogin = gui:FindFirstChild("Login")
            if telaLogin and telaLogin.Visible and not entrando then
                telaLogin:SetAttribute("SamhubEscondido", nil)
                telaLogin.Visible = false
            end
            if S.MINIMIZAR_AUTO and janelaAberta() then mostrarBolha() end
        end))

        local function cobre(obj, ponto)
            if not obj or not obj.Visible then return false end
            local pos, tam = obj.AbsolutePosition, obj.AbsoluteSize
            return ponto.X >= pos.X and ponto.X <= pos.X + tam.X and ponto.Y >= pos.Y and ponto.Y <= pos.Y + tam.Y
        end
        Utils.esconderMenuSeCobrir = function(ponto)
            local escondidos = {}
            for _, obj in ipairs({ moldura, bolha, hud, gui:FindFirstChild("Toasts") or false, gui:FindFirstChild("Login") or false }) do
                if obj and cobre(obj, ponto) then
                    obj:SetAttribute("SamhubEscondido", true)
                    obj.Visible = false
                    table.insert(escondidos, obj)
                end
            end
            if #escondidos == 0 then return nil end
            return function()
                for _, obj in ipairs(escondidos) do
                    if obj.Parent and obj:GetAttribute("SamhubEscondido") then
                        obj:SetAttribute("SamhubEscondido", nil)
                        obj.Visible = true
                    end
                end
            end
        end
        maid:Add(function() Utils.esconderMenuSeCobrir = nil end)

        irPara(1)
        mostrarStatus(E.status, E.statusTipo)
        atualizarEstado()
        renderHistorico()
        renderFila()
        pop()

        UI.gui = gui
        return gui
    end

    return UI
end
