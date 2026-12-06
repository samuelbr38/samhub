return function(App)
    local Config, Utils = App.Config, App.Utils
    local S = Config.SAMHUB
    local Players = game:GetService("Players")
    local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

    local Popups = {}
    local rodando = false
    local conexoes = {}
    local candidatos = setmetatable({}, { __mode = "k" })
    local marcados = setmetatable({}, { __mode = "k" })
    local falhas = setmetatable({}, { __mode = "k" })
    local esperarAte = 0

    local alvosCash = {}
    for _, t in ipairs(S.TEXTO_CASH_OUT) do alvosCash[Utils.normalizar(t)] = true end
    local alvosDone = {}
    for _, t in ipairs(S.TEXTO_DONE) do alvosDone[Utils.normalizar(t)] = true end
    local candidatosDone = setmetatable({}, { __mode = "k" })

    local function registrar(d)
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local t = Utils.normalizar(d.Text)
            if alvosCash[t] then candidatos[d] = true end
            if alvosDone[t] then candidatosDone[d] = true end
        end
    end

    local function coletar()
        for _, d in ipairs(PlayerGui:GetDescendants()) do registrar(d) end
    end

    local function centro(obj)
        return obj.AbsolutePosition + obj.AbsoluteSize / 2
    end

    local function acharCheque()
        for label in pairs(candidatos) do
            if not label.Parent then
                candidatos[label] = nil
            elseif alvosCash[Utils.normalizar(label.Text)] and Utils.naTela(label) then
                local botao = Utils.alvoDoTexto(label)
                local quadro, doCheque = botao.Parent, nil
                for _ = 1, 8 do
                    if not quadro or quadro:IsA("LayerCollector") then break end
                    local tudo = string.lower(Utils.textos(quadro))
                    if Utils.temAlguma(tudo, S.TEXTOS_NAO_MOSTRAR) then return botao, quadro end
                    if not doCheque and Utils.temAlguma(tudo, S.TEXTOS_CHEQUE) then doCheque = quadro end
                    quadro = quadro.Parent
                end
                if doCheque then return botao, doCheque end
            end
        end
        return nil
    end
    Popups.acharCheque = acharCheque

    local function fotoDe(obj)
        local partes = {}
        local function anotar(o)
            if o:IsA("GuiObject") then
                table.insert(partes, o.Name .. ":" .. tostring(Utils.visivel(o)) .. ":" .. tostring(o.BackgroundColor3)
                    .. ":" .. tostring(o.BackgroundTransparency))
                if o:IsA("ImageLabel") or o:IsA("ImageButton") then
                    table.insert(partes, o.Image .. ":" .. tostring(o.ImageColor3) .. ":" .. tostring(o.ImageTransparency))
                end
                if o:IsA("TextLabel") or o:IsA("TextButton") then table.insert(partes, o.Text) end
            elseif o:IsA("UIStroke") then
                table.insert(partes, tostring(o.Color) .. ":" .. tostring(o.Enabled))
            end
        end
        anotar(obj)
        for _, d in ipairs(obj:GetDescendants()) do anotar(d) end
        return table.concat(partes, "|")
    end

    local function textoCurto(obj)
        return #Utils.limpar(Utils.textoDe(obj)) <= 2
    end

    local function ehDoCash(obj, botaoCash)
        if type(botaoCash) == "table" then
            for _, b in ipairs(botaoCash) do
                if ehDoCash(obj, b) then return true end
            end
            return false
        end
        return obj == botaoCash or obj:IsAncestorOf(botaoCash) or botaoCash:IsAncestorOf(obj)
    end

    local function caixaNaoMostrar(quadro, botaoCash, textosCaixa)
        textosCaixa = textosCaixa or S.TEXTOS_NAO_MOSTRAR
        for _, d in ipairs(quadro:GetDescendants()) do
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and Utils.naTela(d)
                and Utils.temAlguma(string.lower(Utils.limpar(d.Text)), textosCaixa) then
                local linhaBotao = d:IsA("GuiButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
                if linhaBotao and quadro:IsAncestorOf(linhaBotao) and not ehDoCash(linhaBotao, botaoCash) then
                    return linhaBotao, linhaBotao
                end

                local linha = d.Parent
                for _ = 1, 2 do
                    if not linha or linha == quadro.Parent or linha:IsA("LayerCollector") then break end
                    local melhor, menor = nil, 160
                    for _, b in ipairs(linha:GetDescendants()) do
                        if b:IsA("GuiButton") and b ~= d and Utils.naTela(b) and textoCurto(b) and not ehDoCash(b, botaoCash) then
                            local dist = (centro(b) - centro(d)).Magnitude
                            if dist < menor then melhor, menor = b, dist end
                        end
                    end
                    if melhor then return melhor, linha end
                    linha = linha.Parent
                end

                local area = d.Parent
                local inicioTexto = Vector2.new(d.AbsolutePosition.X, centro(d).Y)
                local melhor, menor = nil, 80
                for _, o in ipairs(area:GetDescendants()) do
                    if o:IsA("GuiObject") and o ~= d and not o:IsA("TextLabel") and Utils.naTela(o) and not ehDoCash(o, botaoCash) then
                        local tam = o.AbsoluteSize
                        local proporcao = tam.X / math.max(tam.Y, 1)
                        if tam.X >= 8 and tam.X <= 60 and proporcao > 0.6 and proporcao < 1.6 then
                            local dist = (centro(o) - inicioTexto).Magnitude
                            if dist < menor then melhor, menor = o, dist end
                        end
                    end
                end
                if melhor then return melhor, area end
                if ehDoCash(area, botaoCash) then return nil end
                return area, area
            end
        end
        return nil
    end

    local function marcarNaoMostrar(quadro, botaoCash)
        if marcados[quadro] then return true end
        local alvo, area = caixaNaoMostrar(quadro, botaoCash)
        if not alvo then
            Utils.aviso("cheque: não achei a caixinha 'Do not show again'")
            return false
        end
        local antes = fotoDe(area)
        local ok = Utils.clicar(alvo, area, function() return fotoDe(area) ~= antes end, 1.2, 2)
        marcados[quadro] = true
        if not ok then Utils.aviso("cheque: cliquei na caixinha, mas não vi ela mudar") end
        return ok
    end

    function Popups.resolverCheque()
        if os.clock() < esperarAte then return false end
        local botao, quadro = acharCheque()
        if not botao then return false end

        Utils.log("cheque do banco na tela: marcando 'não mostrar de novo' e apertando Cash Out", "info")
        local marcou = marcarNaoMostrar(quadro, botao)
        task.wait(0.25)
        if not botao.Parent or not Utils.naTela(botao) then
            botao = acharCheque()
            if not botao then return true end
        end

        local ok = Utils.clicar(botao, quadro, function()
            return not botao.Parent or not Utils.naTela(botao)
        end, 2.5)
        if ok then
            marcados[quadro], falhas[quadro] = nil, nil
            Utils.notificar("💵 Cheque: " .. (marcou and "marquei 'não mostrar de novo' e " or "") .. "apertei Cash Out", "ok")
            return true
        end

        falhas[quadro] = (falhas[quadro] or 0) + 1
        if falhas[quadro] >= 3 then
            falhas[quadro] = nil
            esperarAte = os.clock() + 30
            Utils.notificar("Não consegui apertar o Cash Out do cheque. Aperte você (tento de novo em 30s).", "aviso")
        end
        return false
    end

    local marcadosItens = setmetatable({}, { __mode = "k" })
    local falhasItens = 0
    local pausaItensAte = 0

    local function quadroCom(label, textosBotao)
        local quadro = label.Parent
        for _ = 1, 6 do
            if not quadro or quadro:IsA("LayerCollector") then return nil end
            local botao = Utils.acharBotao(quadro, textosBotao)
            if botao then return quadro, botao end
            quadro = quadro.Parent
        end
        return nil
    end

    local function acharTextoNaTela(textos, menos)
        for _, d in ipairs(PlayerGui:GetDescendants()) do
            if d:IsA("TextLabel") or d:IsA("TextButton") then
                local t = string.lower(string.gsub(Utils.limpar(d.Text), "%s+", " "))
                if t ~= "" and Utils.temAlguma(t, textos) and not (menos and Utils.temAlguma(t, menos)) and Utils.naTela(d) then
                    return d
                end
            end
        end
        return nil
    end

    function Popups.resolverVerItens()
        if os.clock() < pausaItensAte then return false end

        local aviso = acharTextoNaTela(S.TEXTOS_NEGOU_ITENS)
        if aviso then
            local quadro, okay = quadroCom(aviso, S.TEXTO_OKAY)
            if okay then
                Utils.clicar(okay, quadro, function() return not okay.Parent or not Utils.naTela(okay) end, 2)
                Utils.log("ver itens: apertei Okay no aviso de 'negar sempre'", "info")
                return true
            end
        end

        local pergunta = acharTextoNaTela(S.TEXTOS_VER_ITENS, S.TEXTOS_NEGOU_ITENS)
        if not pergunta then return false end
        local quadro, botaoNao = quadroCom(pergunta, S.TEXTO_NAO)
        if not botaoNao then return false end
        local botaoSim = Utils.acharBotao(quadro, S.TEXTO_SIM)

        if not marcadosItens[quadro] then
            marcadosItens[quadro] = true
            local evitar = { botaoNao }
            if botaoSim then table.insert(evitar, botaoSim) end
            local alvo, area = caixaNaoMostrar(quadro, evitar, S.TEXTOS_SEMPRE_ESCOLHA)
            if alvo and not ehDoCash(alvo, evitar) then
                local antes = fotoDe(area)
                local ok = Utils.clicar(alvo, area, function() return fotoDe(area) ~= antes end, 1.2, 2)
                if not ok then Utils.aviso("ver itens: cliquei em 'Always use this choice', mas não vi ela mudar") end
                task.wait(0.25)
            else
                Utils.aviso("ver itens: não achei a caixinha 'Always use this choice' (aperto No mesmo assim)")
            end
        end

        if not botaoNao.Parent or not Utils.naTela(botaoNao) then return true end
        local ok = Utils.clicar(botaoNao, quadro, function()
            return not botaoNao.Parent or not Utils.naTela(botaoNao)
        end, 2.5)
        if ok then
            falhasItens = 0
            Utils.notificar("👀 Pedido para ver seus itens: marquei 'sempre' e apertei No", "ok")
            return true
        end
        falhasItens += 1
        if falhasItens >= 3 then
            falhasItens = 0
            pausaItensAte = os.clock() + 30
            Utils.notificar("Não consegui apertar No no pedido para ver seus itens. Aperte você (tento de novo em 30s).", "aviso")
        end
        return false
    end

    local marcadosEvento = setmetatable({}, { __mode = "k" })
    local falhasEvento = 0
    local pausaEventoAte = 0

    function Popups.resolverEvento()
        if os.clock() < pausaEventoAte then return false end
        local pergunta = acharTextoNaTela(S.TEXTOS_EVENTO)
        if not pergunta then return false end
        local quadro, botaoNao = quadroCom(pergunta, S.TEXTO_NAO)
        if not botaoNao then return false end
        local botaoSim = Utils.acharBotao(quadro, S.TEXTO_SIM)

        if not marcadosEvento[quadro] then
            marcadosEvento[quadro] = true
            local evitar = { botaoNao }
            if botaoSim then table.insert(evitar, botaoSim) end
            local alvo, area = caixaNaoMostrar(quadro, evitar, S.TEXTOS_NAO_MOSTRAR)
            if alvo and not ehDoCash(alvo, evitar) then
                local antes = fotoDe(area)
                local ok = Utils.clicar(alvo, area, function() return fotoDe(area) ~= antes end, 1.2, 2)
                if not ok then Utils.aviso("evento: cliquei em 'Do not show again', mas não vi ela mudar") end
                task.wait(0.25)
            else
                Utils.aviso("evento: não achei a caixinha 'Do not show again' (aperto No mesmo assim)")
            end
        end

        if not botaoNao.Parent or not Utils.naTela(botaoNao) then return true end
        local ok = Utils.clicar(botaoNao, quadro, function()
            return not botaoNao.Parent or not Utils.naTela(botaoNao)
        end, 2.5)
        if ok then
            falhasEvento = 0
            Utils.notificar("🎄 Aviso de evento: marquei 'não mostrar' e apertei No", "ok")
            return true
        end
        falhasEvento += 1
        if falhasEvento >= 3 then
            falhasEvento = 0
            pausaEventoAte = os.clock() + 30
            Utils.notificar("Não consegui apertar No no aviso de evento. Aperte você (tento de novo em 30s).", "aviso")
        end
        return false
    end

    local falhasRecebido = 0
    local pausaRecebidoAte = 0
    local fechandoRecebido = false

    local function acharTelaRecebido()
        for label in pairs(candidatosDone) do
            if not label.Parent then
                candidatosDone[label] = nil
            elseif alvosDone[Utils.normalizar(label.Text)] and Utils.naTela(label) then
                local botao = Utils.alvoDoTexto(label)
                local quadro = botao.Parent
                for _ = 1, 4 do
                    if not quadro or quadro:IsA("LayerCollector") then break end
                    local proximo = Utils.acharBotao(quadro, S.TEXTO_PROXIMO)
                    if proximo and proximo ~= botao then return botao, quadro end
                    quadro = quadro.Parent
                end
            end
        end
        return nil
    end
    Popups.acharTelaRecebido = acharTelaRecebido

    function Popups.resolverRecebido()
        if not S.FECHAR_ITEM_RECEBIDO or fechandoRecebido or os.clock() < pausaRecebidoAte then return false end
        local done, quadro = acharTelaRecebido()
        if not done or not Utils.naTela(done) then return false end
        fechandoRecebido = true
        local ok = Utils.clicar(done, quadro, nil, 2, 2)
        fechandoRecebido = false
        if ok then
            falhasRecebido = 0
            Utils.log("item recebido: apertei Done", "info")
            return true
        end
        falhasRecebido += 1
        if falhasRecebido >= 3 then
            falhasRecebido = 0
            pausaRecebidoAte = os.clock() + 30
            Utils.notificar("Não consegui apertar Done na tela do item recebido. Aperte você (tento de novo em 30s).", "aviso")
        end
        return false
    end

    local function naoFicarParado()
        if not S.ANTI_AFK then return end
        pcall(function()
            local VirtualUser = game:GetService("VirtualUser")
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
        Utils.log("anti-inatividade: mexi para o jogo não te desconectar", "debug")
    end

    local TeleportService = game:GetService("TeleportService")
    local GuiService = game:GetService("GuiService")
    local voltando = false

    local function ehOutroAparelho(texto, codigo)
        local t = string.lower(tostring(texto or ""))
        if codigo == 273 then return true end
        return string.find(t, "same account", 1, true) ~= nil or string.find(t, "another device", 1, true) ~= nil
            or string.find(t, "mesma conta", 1, true) ~= nil or string.find(t, "outro dispositivo", 1, true) ~= nil
    end

    local function agendarScript()
        local agendar = (typeof(queue_on_teleport) == "function" and queue_on_teleport)
            or (typeof(queueonteleport) == "function" and queueonteleport)
            or (type(syn) == "table" and syn.queue_on_teleport)
            or (type(fluxus) == "table" and fluxus.queue_on_teleport)
        if type(agendar) ~= "function" or not S.URL_MAIN then return false end
        local codigo = 'loadstring(game:HttpGet("' .. S.URL_MAIN .. '?v=" .. tostring(os.time())))()'
        return (pcall(agendar, codigo))
    end

    local function voltar(motivo)
        if voltando or not S.VOLTAR_SE_CAIR then return end
        local codigo
        pcall(function() codigo = GuiService:GetErrorCode().Value end)
        if ehOutroAparelho(motivo, codigo) then
            Utils.log("A conta entrou em outro aparelho: não vou entrar de novo sozinho", "aviso")
            return
        end
        voltando = true
        Utils.log("O Roblox desconectou (" .. tostring(motivo) .. "): entrando de novo em 5 s", "aviso")
        if not agendarScript() then
            Utils.log("Não deu para ligar o script sozinho depois de entrar (o executor não tem queue_on_teleport). "
                .. "Ligue na mão ou coloque o script no auto-execute do Delta.", "aviso")
        end
        task.wait(5)
        local jogador = Players.LocalPlayer
        for tentativa = 1, 40 do
            if tentativa <= 3 and game.JobId ~= "" then
                pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, jogador) end)
            else
                pcall(function() TeleportService:Teleport(game.PlaceId, jogador) end)
            end
            task.wait(15)
        end
    end
    Popups.voltar = voltar

    local function vigiarQueda()
        table.insert(conexoes, GuiService.ErrorMessageChanged:Connect(function(msg)
            if rodando and type(msg) == "string" and msg ~= "" then task.spawn(voltar, msg) end
        end))
        pcall(function()
            local sobreposicao = game:GetService("CoreGui"):WaitForChild("RobloxPromptGui", 10):WaitForChild("promptOverlay", 10)
            if not rodando then return end
            table.insert(conexoes, sobreposicao.ChildAdded:Connect(function(filho)
                if not rodando then return end
                if filho.Name == "ErrorPrompt" then
                    task.wait(0.5)
                    local texto
                    pcall(function() texto = GuiService:GetErrorMessage() end)
                    task.spawn(voltar, texto or "ErrorPrompt")
                end
            end))
        end)
    end

    function Popups.iniciar()
        if rodando then return end
        rodando = true
        task.spawn(vigiarQueda)
        table.insert(conexoes, Players.LocalPlayer.Idled:Connect(naoFicarParado))
        table.insert(conexoes, PlayerGui.DescendantAdded:Connect(registrar))
        coletar()
        task.spawn(function()
            local ultimaColeta = os.clock()
            local ultimoConserto = 0
            local volta = 0
            while rodando do
                task.wait(1)
                volta += 1
                if volta % 3 == 0 then pcall(Utils.destravarRecentes) end
                if (S.AUTO_CASH_OUT or S.FECHAR_ITEM_RECEBIDO) and os.clock() - ultimaColeta > 10 then
                    ultimaColeta = os.clock()
                    coletar()
                end
                if S.AUTO_CASH_OUT then
                    local ok, err = pcall(Popups.resolverCheque)
                    if not ok then Utils.aviso("cheque: " .. tostring(err)) end
                end
                if S.FECHAR_ITEM_RECEBIDO then
                    local ok, err = pcall(Popups.resolverRecebido)
                    if not ok then Utils.aviso("item recebido: " .. tostring(err)) end
                end
                if os.clock() - ultimoConserto > 4 and App.Casa and App.Casa.consertarLista then
                    ultimoConserto = os.clock()
                    local ok, err = pcall(App.Casa.consertarLista)
                    if not ok then Utils.aviso("consertar lista: " .. tostring(err)) end
                end
                if S.NEGAR_VER_ITENS then
                    local ok, err = pcall(Popups.resolverVerItens)
                    if not ok then Utils.aviso("ver itens: " .. tostring(err)) end
                end
                if S.NEGAR_EVENTO then
                    local ok, err = pcall(Popups.resolverEvento)
                    if not ok then Utils.aviso("evento: " .. tostring(err)) end
                end
            end
        end)
    end

    function Popups.parar()
        rodando = false
        for _, c in ipairs(conexoes) do c:Disconnect() end
        conexoes = {}
    end

    return Popups
end
