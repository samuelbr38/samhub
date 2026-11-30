return function(App)
    local Config, Utils = App.Config, App.Utils
    local S, E = Config.SAMHUB, Config.Estado
    local Players = game:GetService("Players")
    local PathfindingService = game:GetService("PathfindingService")
    local Eu = Players.LocalPlayer
    local PlayerGui = Eu:WaitForChild("PlayerGui")

    local Casa = {}
    local ocupado = false
    function Casa.ocupado() return ocupado end
    Casa.naoRepetir = false
    Casa.ultimoMotivo = nil

    local TECLAS_NUMERO = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }
    local PALAVRAS_PORTA = { "door", "porta", "entrance", "entrada", "exit" }
    local SO_XZ = Vector3.new(1, 0, 1)

    local function personagem()
        local char = Eu.Character
        local humanoide = char and char:FindFirstChildOfClass("Humanoid")
        local raiz = char and char:FindFirstChild("HumanoidRootPart")
        return humanoide, raiz
    end

    local function posicaoDe(obj)
        if not obj then return nil end
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Attachment") then return obj.WorldPosition end
        if obj:IsA("Model") then
            local ok, cf = pcall(obj.GetPivot, obj)
            return ok and cf.Position or nil
        end
        return nil
    end

    local function cframeDe(obj)
        if not obj then return nil end
        if obj:IsA("BasePart") then return obj.CFrame end
        if obj:IsA("Attachment") then return obj.WorldCFrame end
        if obj:IsA("Model") then
            local ok, cf = pcall(obj.GetPivot, obj)
            return ok and cf or nil
        end
        return nil
    end

    local function nomesAcima(obj, niveis)
        local partes, atual = {}, obj
        for _ = 1, niveis do
            if not atual or atual == workspace or atual == game then break end
            table.insert(partes, atual.Name)
            atual = atual.Parent
        end
        return string.lower(table.concat(partes, " "))
    end

    local function esperar(fn, segundos)
        local resultado, t = fn(), 0
        while not resultado and t < segundos do
            task.wait(0.25)
            t += 0.25
            resultado = fn()
        end
        return resultado
    end

    local function distanciaXZ(a, b)
        return ((a - b) * SO_XZ).Magnitude
    end

    local function terrenoDe(obj)
        local terreno, atual = nil, obj
        while atual and atual ~= workspace and atual ~= game do
            if atual:IsA("Model") then terreno = atual end
            atual = atual.Parent
        end
        return terreno
    end

    local labelPlaca, pastaPlaca = nil, nil

    local function alvosPlaca()
        local alvos = {}
        for _, padrao in ipairs(S.PADROES_PLACA_CASA) do
            table.insert(alvos, string.format(padrao, string.lower(Eu.Name)))
            table.insert(alvos, string.format(padrao, string.lower(Eu.DisplayName)))
        end
        return alvos
    end

    local function ehPlaca(d, alvos)
        if not d:IsA("TextLabel") then return false end
        local texto = Utils.normalizar(d.Text)
        for _, alvo in ipairs(alvos) do
            if string.find(texto, alvo, 1, true) then return true end
        end
        return false
    end

    local function placaDe(d)
        local placa = d:FindFirstAncestorWhichIsA("BillboardGui")
        local peca = placa and (placa.Adornee or placa.Parent)
        local referencia = cframeDe(peca)
        if not referencia then return nil end
        return {
            posicao = referencia:PointToWorldSpace(placa.StudsOffsetWorldSpace),
            referencia = referencia,
            peca = peca,
            placa = placa,
            terreno = terrenoDe(peca),
        }
    end

    function Casa.acharPlaca()
        local alvos = alvosPlaca()
        if labelPlaca and labelPlaca.Parent and ehPlaca(labelPlaca, alvos) then
            local p = placaDe(labelPlaca)
            if p then return p end
        end
        labelPlaca = nil

        local lugares = {}
        if pastaPlaca and pastaPlaca.Parent then table.insert(lugares, pastaPlaca) end
        table.insert(lugares, PlayerGui)
        table.insert(lugares, workspace)
        for _, raizBusca in ipairs(lugares) do
            for _, d in ipairs(raizBusca:GetDescendants()) do
                if ehPlaca(d, alvos) then
                    local p = placaDe(d)
                    if p then
                        labelPlaca = d
                        if p.placa:IsDescendantOf(PlayerGui) then
                            pastaPlaca = p.placa.Parent
                        elseif p.terreno and p.terreno.Parent and p.terreno.Parent ~= workspace then
                            pastaPlaca = p.terreno.Parent
                        end
                        return p
                    end
                end
            end
        end
        return nil
    end

    local function portasDa(placa)
        local lista = {}
        if not placa or not placa.terreno then return lista end
        for _, d in ipairs(placa.terreno:GetDescendants()) do
            if (d:IsA("BasePart") or d:IsA("Model")) and Utils.temAlguma(string.lower(d.Name), PALAVRAS_PORTA) then
                local p = posicaoDe(d)
                if p then table.insert(lista, p) end
            end
        end
        return lista
    end

    local tipoAtual = nil
    local casaAtual = nil
    local goFalhouPara = nil

    local function mesmaCasa(a, b)
        if not a or not b then return false end
        if Utils.normalizar(a.nomeOriginal or a.nome) ~= Utils.normalizar(b.nomeOriginal or b.nome) then return false end
        return not a.tipo or not b.tipo or Utils.normalizar(a.tipo) == Utils.normalizar(b.tipo)
    end

    function Casa.esquecerCasaAtual()
        casaAtual = nil
        Casa.ultimoTradeEm = os.clock()
    end

    Casa.listaTravada = false
    local TEXTO_LISTA_TRAVADA = "O jogo travou a lista MY HOMES (o botão parou de funcionar, até na mão). "
        .. "Saia e entre no jogo de novo e aperte ATIVAR."
    local function semClique(b)
        if not b or not b:IsA("GuiButton") then return false end
        local c, a = Utils.qtdConexoes(b.MouseButton1Click), Utils.qtdConexoes(b.Activated)
        return c ~= nil and c + a == 0
    end

    local uiManager
    local function gerenciador()
        if uiManager == nil then
            local ok, um = pcall(function()
                return require(game:GetService("ReplicatedStorage"):WaitForChild("Fsys", 3)).load("UIManager")
            end)
            uiManager = (ok and type(um) == "table" and type(um.set_app_visibility) == "function"
                and type(um.apps) == "table") and um or false
        end
        return uiManager or nil
    end
    local function appDoPainel(painel)
        local tela = painel and painel:FindFirstAncestorWhichIsA("ScreenGui")
        local um = gerenciador()
        if not tela or not um then return nil end
        local app = um.apps[tela.Name]
        if type(app) ~= "table" then return nil end
        return um, tela.Name, app
    end

    local consertados = setmetatable({}, { __mode = "k" })
    local jaFuncionou = setmetatable({}, { __mode = "k" })
    local function ehBotaoDoJogo(b)
        if type(b) ~= "table" then return nil end
        local ok, caixa = pcall(rawget, b, "click_box")
        if not ok or typeof(caixa) ~= "Instance" or not caixa:IsA("GuiButton") or not caixa.Parent then return nil end
        if type(b.mouse_button1_click) ~= "function" then return nil end
        return caixa
    end
    local function consertarUm(b, nome)
        local caixa = ehBotaoDoJogo(b)
        if not caixa or consertados[caixa] then return 0 end
        if not semClique(caixa) then
            local c = Utils.qtdConexoes(caixa.MouseButton1Click)
            if c and c > 0 then jaFuncionou[caixa] = true end
            return 0
        end
        if not jaFuncionou[caixa] then return 0 end
        consertados[caixa] = true
        caixa.MouseButton1Click:Connect(function()
            local ativo = true
            if type(b._is_active) == "function" then
                local ok, v = pcall(b._is_active, b)
                ativo = not ok or v
            end
            if ativo and type(b.mouse_button1_click) == "function" then pcall(b.mouse_button1_click) end
        end)
        local texto = Utils.limpar(Utils.textoDe(caixa) or "")
        Utils.log("consertei o botão " .. (texto ~= "" and ("'" .. texto .. "'") or nome)
            .. " do jogo (" .. tostring(caixa.Name) .. "): o jogo tinha tirado a função dele", "aviso")
        return 1
    end
    local function consertarBotoes(app)
        if type(app) ~= "table" then return 0 end
        local n = 0
        for campo, valor in pairs(app) do
            if type(valor) == "table" and campo ~= "UIManager" then
                if ehBotaoDoJogo(valor) then
                    n += consertarUm(valor, tostring(campo))
                else
                    local vistos = 0
                    for _, item in pairs(valor) do
                        vistos += 1
                        if vistos > 300 then break end
                        if ehBotaoDoJogo(item) then n = n + consertarUm(item, tostring(campo)) end
                    end
                end
            end
        end
        return n
    end
    function Casa.consertarTelas()
        local um = gerenciador()
        if not um then return 0 end
        local n = 0
        for nome, app in pairs(um.apps) do
            local ok, visivel = pcall(um.is_visible, nome)
            local dela = string.find(nome, "House", 1, true) or string.find(nome, "Trade", 1, true)
            if dela and ok and visivel then n = n + consertarBotoes(app) end
        end
        return n
    end
    Casa.consertarLista = Casa.consertarTelas

    local function modeloDaCasa(placa)
        if not placa or not placa.peca then return nil end
        local melhor, tamanhoMelhor, maiorLado = nil, nil, 0
        local atual = placa.peca
        while atual and atual ~= workspace and atual ~= game do
            if atual:IsA("Model") then
                local ok, _, tamanho = pcall(atual.GetBoundingBox, atual)
                if ok and tamanho then
                    local lado = math.max(tamanho.X, tamanho.Z)
                    if lado <= 250 and lado > maiorLado then
                        melhor, tamanhoMelhor, maiorLado = atual, tamanho, lado
                    end
                end
            end
            atual = atual.Parent
        end
        return melhor, tamanhoMelhor
    end

    local function chaveDaCasa(placa)
        local _, tamanho = modeloDaCasa(placa)
        if not tamanho then return "padrao" end
        local function arredondar(v) return math.floor(v / 6 + 0.5) * 6 end
        local a, b = arredondar(tamanho.X), arredondar(tamanho.Z)
        return string.format("%dx%d", math.max(a, b), math.min(a, b))
    end

    local function baseTipo(t)
        t = string.gsub(string.lower(tostring(t or "")), "[^%w]", "")
        t = string.gsub(t, "home$", "")
        t = string.gsub(t, "house$", "")
        return t
    end
    local function pareceMesmoTipo(nomeModelo, tipo)
        if not nomeModelo or not tipo then return nil end
        local a, b = baseTipo(nomeModelo), baseTipo(tipo)
        if a == "" or b == "" then return nil end
        return a == b
    end

    local impressoes = {}
    local function chaveImpressao(alvo)
        return Utils.normalizar(alvo.nomeOriginal or alvo.nome) .. "|" .. Utils.normalizar(alvo.tipo or "")
    end
    local function impressaoAgora()
        local placa = Casa.acharPlaca()
        if not placa then return nil end
        local modelo = modeloDaCasa(placa)
        return (modelo and modelo.Name or "?") .. ":" .. chaveDaCasa(placa)
    end
    local function lembrarImpressao(alvo)
        local i = impressaoAgora()
        if i and alvo then impressoes[chaveImpressao(alvo)] = i end
    end
    local function bateImpressao(alvo)
        local guardada = alvo and impressoes[chaveImpressao(alvo)]
        if not guardada then return nil end
        local agora = impressaoAgora()
        if not agora then return nil end
        return agora == guardada
    end

    local function assinaturaDe(obj)
        local pai = obj.Parent
        local avo = pai and pai.Parent
        return {
            nome = obj.Name,
            classe = obj.ClassName,
            pai = pai and pai.Name or "",
            avo = avo and avo.Name or "",
        }
    end

    local function bateAssinatura(obj, a)
        if obj.Name ~= a.nome or obj.ClassName ~= a.classe then return false end
        local pai = obj.Parent
        if (pai and pai.Name or "") ~= a.pai then return false end
        local avo = pai and pai.Parent
        return (avo and avo.Name or "") == a.avo
    end

    local caixaGuardada, buscaMundoCaixa = nil, 0
    function Casa.acharCaixaPorObjeto(placa)
        local a = S.CAIXA_OBJETO
        if type(a) ~= "table" or type(a.nome) ~= "string" or not placa then return nil end
        local centro = placa.referencia.Position

        local g = caixaGuardada
        if g and g.Parent and bateAssinatura(g, a) then
            local p = posicaoDe(g)
            if p and (p - centro).Magnitude < S.DISTANCIA_CAIXA_CORREIO then return p, g end
        end
        caixaGuardada = nil

        local melhor, menor = nil, S.DISTANCIA_CAIXA_CORREIO
        local modelo = modeloDaCasa(placa)
        local mundo = os.clock() - buscaMundoCaixa > 20 and workspace or false
        for _, lugar in ipairs({ modelo or false, placa.terreno or false, mundo }) do
            if lugar then
                if lugar == workspace then buscaMundoCaixa = os.clock() end
                for _, d in ipairs(lugar:GetDescendants()) do
                    if bateAssinatura(d, a) then
                        local p = posicaoDe(d)
                        if p and (p - centro).Magnitude < menor then melhor, menor = d, (p - centro).Magnitude end
                    end
                end
                if melhor then break end
            end
        end
        caixaGuardada = melhor
        return melhor and posicaoDe(melhor), melhor
    end

    local function aprenderObjeto(obj)
        if not obj or not obj.Parent then return end
        if Utils.temAlguma(nomesAcima(obj, 4), PALAVRAS_PORTA) then return end
        local nova = assinaturaDe(obj)
        local velha = S.CAIXA_OBJETO
        if type(velha) == "table" and velha.nome == nova.nome and velha.pai == nova.pai and velha.avo == nova.avo then
            return
        end
        S.CAIXA_OBJETO = nova
        if App.salvarAjustes then App.salvarAjustes() end
        Utils.setStatus("Aprendi qual é a caixa de correio ('" .. nova.nome .. "'). Agora acho ela em qualquer casa! 📮", "ok")
    end

    local function aprendidaPara(chave)
        local o = S.CAIXAS[chave]
        if type(o) == "table" and type(o.x) == "number" then return o end
        local a1, b1 = string.match(chave, "^(%d+)x(%d+)$")
        a1, b1 = tonumber(a1), tonumber(b1)
        if not a1 then return nil end
        local melhor, menor = nil, 13
        for outra, valor in pairs(S.CAIXAS) do
            local a2, b2 = string.match(outra, "^(%d+)x(%d+)$")
            a2, b2 = tonumber(a2), tonumber(b2)
            if a2 and type(valor) == "table" and type(valor.x) == "number" then
                local diferenca = math.abs(a1 - a2) + math.abs(b1 - b2)
                if diferenca < menor then melhor, menor = valor, diferenca end
            end
        end
        return melhor
    end

    local function posicaoSalva(placa)
        if not placa or type(S.CAIXAS) ~= "table" then return nil end
        local o = aprendidaPara(chaveDaCasa(placa))
        if not o then return nil end
        return placa.referencia:PointToWorldSpace(Vector3.new(o.x, o.y, o.z))
    end

    local function guardarPosicao(placa, raiz)
        if type(S.CAIXAS) ~= "table" then S.CAIXAS = {} end
        local o = placa.referencia:PointToObjectSpace(raiz.Position)
        S.CAIXAS[chaveDaCasa(placa)] = { x = o.X, y = o.Y, z = o.Z, tipo = tipoAtual }
        if App.salvarAjustes then App.salvarAjustes() end
    end

    local function candidatosMail(placa)
        local lista = {}
        if not placa then return lista end
        local centro = placa.referencia.Position
        local vistos = {}
        for _, d in ipairs((modeloDaCasa(placa) or placa.terreno or workspace):GetDescendants()) do
            if (d:IsA("Model") or d:IsA("BasePart")) and string.find(string.lower(d.Name), "mail", 1, true)
                and not Utils.temAlguma(nomesAcima(d, 4), PALAVRAS_PORTA) then
                local topo = d
                while topo.Parent and topo.Parent ~= workspace and string.find(string.lower(topo.Parent.Name), "mail", 1, true) do
                    topo = topo.Parent
                end
                if not vistos[topo] then
                    vistos[topo] = true
                    local p = posicaoDe(topo)
                    if p and (p - centro).Magnitude < S.DISTANCIA_CAIXA_CORREIO then
                        table.insert(lista, { obj = topo, pos = p })
                    end
                end
            end
        end
        return lista
    end

    function Casa.caixasPerto(placa)
        local posicoes = {}
        for _, c in ipairs(candidatosMail(placa)) do table.insert(posicoes, c.pos) end
        return posicoes
    end

    function Casa.esquecerCaixas()
        S.CAIXAS = {}
        S.CAIXA_OBJETO = nil
        if App.salvarAjustes then App.salvarAjustes() end
        Utils.setStatus("Esqueci a caixa de correio. Vou procurar sozinho de novo.", "info")
    end

    local function botao(textos)
        return Utils.acharBotao(PlayerGui, textos)
    end

    local TEXTOS_MENU_CAIXA = {}
    for _, t in ipairs(S.TEXTO_LISTAR_CASA) do table.insert(TEXTOS_MENU_CAIXA, t) end
    for _, t in ipairs(S.TEXTO_DESLISTAR) do table.insert(TEXTOS_MENU_CAIXA, t) end

    local function menuDaCaixa()
        return botao(TEXTOS_MENU_CAIXA) and botao(S.TEXTO_MENU_CAIXA_EXTRA)
    end

    local function menuAberto()
        return menuDaCaixa() or botao(S.TEXTO_TROCAR_CASA)
    end

    local placaGuardada, placaHora = nil, 0
    local function placaRapida()
        if os.clock() - placaHora > 20 or not (placaGuardada and placaGuardada.peca.Parent) then
            placaGuardada, placaHora = Casa.acharPlaca(), os.clock()
        end
        return placaGuardada
    end

    local candidatosE = setmetatable({}, { __mode = "k" })
    local coletaMundoE = 0

    local function registrarE(d)
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and Utils.normalizar(d.Text) == "e" then
            candidatosE[d] = true
        end
    end

    local function coletarE(incluirMundo)
        for _, d in ipairs(PlayerGui:GetDescendants()) do registrarE(d) end
        if typeof(incluirMundo) == "Instance" then
            for _, d in ipairs(incluirMundo:GetDescendants()) do registrarE(d) end
        elseif incluirMundo then
            for _, d in ipairs(workspace:GetDescendants()) do registrarE(d) end
        end
    end

    local function alvoDoE(label)
        if not label.Parent or Utils.normalizar(label.Text) ~= "e" then
            candidatosE[label] = nil
            return nil
        end
        local tela = label:FindFirstAncestorWhichIsA("LayerCollector")
        if not tela or not tela:IsA("BillboardGui") or not tela.Enabled or not Utils.visivel(label) then return nil end
        local _, raiz = personagem()
        local alvo = tela.Adornee or tela.Parent
        local pos = posicaoDe(alvo)
        if not raiz or not pos or (pos - raiz.Position).Magnitude > 20 then return nil end
        if Utils.temAlguma(nomesAcima(alvo, 5), PALAVRAS_PORTA) then return nil end
        return alvo, pos
    end

    local function acharE(esperado)
        local a = S.CAIXA_OBJETO
        for label in pairs(candidatosE) do
            local ok, alvo, pos = pcall(alvoDoE, label)
            if ok and alvo then
                local caminho = nomesAcima(alvo, 5)
                if string.find(caminho, "mail", 1, true)
                    or (type(a) == "table" and bateAssinatura(alvo, a))
                    or (esperado and distanciaXZ(pos, esperado) < 7) then
                    return label, pos, alvo
                end
            end
        end
        return nil
    end

    function Casa.botaoEVisivel()
        coletarE(false)
        local placa = placaRapida()
        local esperado = Casa.acharCaixaPorObjeto(placa) or posicaoSalva(placa)
        return acharE(esperado) ~= nil
    end

    local ultimoAlvo = nil

    local function aprenderSeAberto()
        if not menuDaCaixa() then return end
        local _, raiz = personagem()
        local placa = placaRapida()
        if not raiz or not placa then return end

        local obj = ultimoAlvo and os.clock() - ultimoAlvo.hora < 15 and ultimoAlvo.obj.Parent and ultimoAlvo.obj
        if not obj then
            local menor = 12
            for _, c in ipairs(candidatosMail(placa)) do
                local d = distanciaXZ(c.pos, raiz.Position)
                if d < menor then obj, menor = c.obj, d end
            end
        end
        if obj then aprenderObjeto(obj) end

        local atual = posicaoSalva(placa)
        if not atual or distanciaXZ(atual, raiz.Position) > 3 then guardarPosicao(placa, raiz) end
    end

    local vigiando = false
    local conexoesVigia = {}

    function Casa.iniciarVigia()
        if vigiando then return end
        vigiando = true
        table.insert(conexoesVigia, PlayerGui.DescendantAdded:Connect(registrarE))
        coletarE(false)
        task.spawn(function()
            local ultimaColeta = os.clock()
            while vigiando do
                task.wait(0.4)
                pcall(function()
                    if menuDaCaixa() then
                        aprenderSeAberto()
                    else
                        for label in pairs(candidatosE) do
                            local alvo = alvoDoE(label)
                            if alvo then
                                ultimoAlvo = { obj = alvo, hora = os.clock() }
                                break
                            end
                        end
                    end
                    if os.clock() - ultimaColeta > 4 then
                        ultimaColeta = os.clock()
                        coletarE(false)
                    end
                    if os.clock() - Utils.ultimoClique < 12 then
                        Utils.cancelarDialogoPerigoso()
                    end
                end)
            end
        end)
    end

    function Casa.pararVigia()
        vigiando = false
        for _, c in ipairs(conexoesVigia) do c:Disconnect() end
        conexoesVigia = {}
    end

    function Casa.salvarPosicaoCaixa()
        local _, raiz = personagem()
        local placa = Casa.acharPlaca()
        if not raiz or not placa then
            Utils.setStatus("Não achei a placa da sua casa para salvar a posição", "erro")
            return false
        end
        guardarPosicao(placa, raiz)
        local menor, obj = 12, nil
        for _, c in ipairs(candidatosMail(placa)) do
            local d = distanciaXZ(c.pos, raiz.Position)
            if d < menor then obj, menor = c.obj, d end
        end
        if obj then aprenderObjeto(obj) else Utils.setStatus("Posição da caixa salva para esse tamanho de casa", "ok") end
        return true
    end

    function Casa.andarAte(destino, portas, perto, parar)
        local humanoide, raiz = personagem()
        if not humanoide or not raiz then return false, "sem personagem" end
        perto = perto or 2.5
        local alvo = Vector3.new(destino.X, raiz.Position.Y, destino.Z)
        local inicio, ultimaPos, parado, ultimoComando = os.clock(), raiz.Position, 0, os.clock()
        humanoide:MoveTo(alvo)

        while distanciaXZ(raiz.Position, destino) > perto do
            task.wait(0.15)
            if parar and parar() then
                humanoide:MoveTo(raiz.Position)
                return true, "parou"
            end
            if (raiz.Position - ultimaPos).Magnitude > 40 then return false, "teleporte" end
            for _, p in ipairs(portas or {}) do
                if distanciaXZ(raiz.Position, p) < 5 and distanciaXZ(destino, p) >= 5 then
                    humanoide:MoveTo(raiz.Position)
                    return false, "porta"
                end
            end
            if (raiz.Position - ultimaPos).Magnitude < 0.2 then parado += 0.15 else parado = 0 end
            ultimaPos = raiz.Position
            if parado > 1 or os.clock() - ultimoComando > 5 then
                if parado > 1 then humanoide.Jump = true end
                humanoide:MoveTo(alvo)
                parado, ultimoComando = 0, os.clock()
            end
            if os.clock() - inicio > S.TEMPO_MAX_ANDANDO then
                humanoide:MoveTo(raiz.Position)
                return false, "tempo"
            end
        end
        humanoide:MoveTo(raiz.Position)
        return true
    end

    local MENSAGENS_ANDAR = {
        porta = "Parei: ia passar perto da porta.",
        teleporte = "Fui teleportado (entrei em algum lugar?). Volte para a frente da casa.",
        tempo = "Demorei demais para chegar na caixa de correio.",
    }

    local function longeDePorta(portas)
        local _, raiz = personagem()
        if not raiz then return false end
        for _, p in ipairs(portas) do
            if distanciaXZ(raiz.Position, p) < 8 then return false end
        end
        return true
    end

    function Casa.irAteCaixa()
        local _, raiz = personagem()
        if not raiz then return nil, "Personagem não carregou" end
        local placa = Casa.acharPlaca()
        if not placa then
            local ate = os.clock() + 8
            while not placa and os.clock() < ate do
                task.wait(0.4)
                placa = Casa.acharPlaca()
            end
        end
        placaGuardada, placaHora = placa, os.clock()
        if not placa then return nil, "Não achei a sua casa (a placa com o seu nome)" end

        local destinos = {}
        local function adicionar(pos, confiavel, nome)
            if not pos then return end
            for _, d in ipairs(destinos) do
                if distanciaXZ(d.pos, pos) < 4 then return end
            end
            table.insert(destinos, { pos = pos, confiavel = confiavel, nome = nome })
        end
        adicionar(Casa.acharCaixaPorObjeto(placa), true, "caixa aprendida")
        adicionar(posicaoSalva(placa), true, "lugar aprendido")
        local candidatos = candidatosMail(placa)
        table.sort(candidatos, function(a, b)
            return distanciaXZ(a.pos, raiz.Position) < distanciaXZ(b.pos, raiz.Position)
        end)
        for i = 1, math.min(#candidatos, S.MAX_CANDIDATOS_CAIXA) do
            adicionar(candidatos[i].pos, false, "procurando (" .. candidatos[i].obj.Name .. ")")
        end

        if os.clock() - coletaMundoE > 30 then
            coletaMundoE = os.clock()
            coletarE(true)
        else
            coletarE(placa.terreno or modeloDaCasa(placa) or false)
        end
        for _, d in ipairs(destinos) do
            local e, pos = acharE(d.pos)
            if e then return e, pos, true end
        end
        if #destinos == 0 then
            return nil, "Não achei a caixa de correio sozinho. Toque nela UMA vez: eu aprendo para sempre 📮"
        end
        if not S.ANDAR_ATE_CAIXA then return nil, "Vá até a sua caixa de correio" end

        local portas = portasDa(placa)
        for _, d in ipairs(destinos) do
            local distancia = distanciaXZ(raiz.Position, d.pos)
            if distancia > S.DISTANCIA_MAX_ANDAR then
                return nil, string.format("Você está longe da sua casa (%.0f studs). Chegue mais perto.", distancia)
            end
            Utils.setStatus(string.format("Indo até a caixa de correio: %s (%.0f studs)...", d.nome, distancia), "espera")

            local achado, posE
            local ultimaColeta = 0
            local ok, motivo = Casa.andarAte(d.pos, portas, 4, function()
                if os.clock() - ultimaColeta > 1 then
                    ultimaColeta = os.clock()
                    coletarE(false)
                end
                achado, posE = acharE(d.pos)
                return achado ~= nil
            end)
            if achado then return achado, posE, true end
            if not ok and (motivo == "teleporte" or motivo == "porta") then
                return nil, MENSAGENS_ANDAR[motivo]
            end
            if ok and d.confiavel and longeDePorta(portas) then return nil, d.pos, true end
        end
        return nil, "Não achei a caixa de correio sozinho. Toque nela UMA vez: eu aprendo para sempre 📮"
    end

    local function tocarNoMundo(posicao)
        local camera = workspace.CurrentCamera
        if not camera or not posicao then return false end
        local ponto, naFrente = camera:WorldToViewportPoint(posicao)
        if not naFrente then return false end
        return Utils.clicarNaTela(ponto.X, ponto.Y)
    end

    function Casa.abrirMenu(espera)
        if menuAberto() then
            aprenderSeAberto()
            return true
        end

        local e, info, confiavel = Casa.irAteCaixa()
        if e then
            local ok, alvo = pcall(alvoDoE, e)
            if ok and alvo then ultimoAlvo = { obj = alvo, hora = os.clock() } end
        end

        if e or confiavel then
            Utils.setStatus("Apertando E na caixa de correio...", "espera")
            Utils.apertarTecla(S.TECLA_INTERAGIR)
            if esperar(menuAberto, 2) then
                aprenderSeAberto()
                return true
            end
            if e then
                local tela = e:FindFirstAncestorWhichIsA("LayerCollector")
                if tela and tela:IsA("ScreenGui") then
                    Utils.clicar(e:FindFirstAncestorWhichIsA("GuiButton") or e)
                elseif typeof(info) == "Vector3" then
                    tocarNoMundo(info)
                end
                if esperar(menuAberto, 2) then
                    aprenderSeAberto()
                    return true
                end
            end
        end

        Utils.setStatus((type(info) == "string" and info) or "Toque na sua caixa de correio: eu continuo sozinho", "aviso")
        local limite = os.clock() + (espera or S.ESPERA_CAIXA_CORREIO)
        local proxima = os.clock() + 4
        while os.clock() < limite do
            if menuAberto() then
                aprenderSeAberto()
                return true
            end
            if os.clock() >= proxima then
                local e2, _, confiavel2 = Casa.irAteCaixa()
                if e2 or confiavel2 then
                    Utils.apertarTecla(S.TECLA_INTERAGIR)
                    if esperar(menuAberto, 2) then
                        aprenderSeAberto()
                        return true
                    end
                end
                proxima = os.clock() + 4
            end
            task.wait(0.25)
        end
        return false
    end

    local function apertarItem(item)
        local numero = tonumber(string.match(Utils.limpar(Utils.textoDe(item)), "%((%d)%)%s*$"))
        if numero and TECLAS_NUMERO[numero] then
            local tela = item:FindFirstAncestorWhichIsA("LayerCollector")
            local antes = tela and Utils.assinatura(tela)
            Utils.apertarTecla(Enum.KeyCode[TECLAS_NUMERO[numero]])
            local mudou = esperar(function()
                return not item.Parent or not Utils.naTela(item) or (tela ~= nil and Utils.assinatura(tela) ~= antes)
            end, 1.2)
            if mudou then return true, "tecla " .. numero end
        end
        return Utils.clicar(item)
    end

    local function confirmarDialogo(segundos, palavras, pronto)
        palavras = palavras or { "trade", "list" }
        local alvos = {}
        for _, t in ipairs(S.CONFIRMAR_LISTAGEM) do alvos[Utils.normalizar(t)] = true end
        local function achar()
            for _, d in ipairs(PlayerGui:GetDescendants()) do
                if (d:IsA("TextLabel") or d:IsA("TextButton")) and alvos[Utils.normalizar(d.Text)] and Utils.naTela(d) then
                    local botaoConfirmar = d:IsA("TextButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
                    local quadro = botaoConfirmar and botaoConfirmar.Parent
                    for _ = 1, 6 do
                        if not quadro or quadro:IsA("LayerCollector") then break end
                        if Utils.temAlguma(string.lower(Utils.textos(quadro)), palavras) then
                            return { botaoConfirmar, quadro }
                        end
                        quadro = quadro.Parent
                    end
                end
            end
            return nil
        end
        local achado = esperar(function()
            local a = achar()
            if a then return a end
            if pronto and pronto() then return "pronto" end
            return nil
        end, segundos or 2.5)
        if not achado or achado == "pronto" then return false end
        local botaoConfirmar, quadro = achado[1], achado[2]
        local proibida = Utils.temPerigo(Utils.textos(quadro))
        if proibida then
            Utils.aviso("não confirmei (" .. proibida .. "): " .. Utils.textos(quadro))
            Utils.cancelarDialogoPerigoso()
            Casa.naoRepetir = true
            Utils.setStatus("Apareceu uma janela de '" .. proibida .. "'. NÃO confirmei e cancelei.", "erro")
            return false
        end
        Utils.setStatus("Confirmando...", "espera")
        return Utils.clicar(botaoConfirmar, quadro)
    end

    local function vendaNaTela(painel)
        if botao(S.TEXTO_DESLISTAR) then return true end
        local t = string.lower(Utils.textos(painel))
        return string.find(t, "listed for trade", 1, true) ~= nil
    end

    local function corDe(obj)
        local partes = {}
        local function anotar(o)
            if (o:IsA("ImageButton") or o:IsA("ImageLabel")) and o.Image ~= "" and o.ImageTransparency < 1 then
                table.insert(partes, tostring(o.ImageColor3))
            end
            if o:IsA("GuiObject") and not o:IsA("TextLabel") and o.BackgroundTransparency < 1 then
                table.insert(partes, tostring(o.BackgroundColor3))
            end
        end
        anotar(obj)
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("GuiObject") and Utils.visivel(d) then anotar(d) end
        end
        return table.concat(partes, "|")
    end

    local function selecionada(casas)
        if #casas == 0 or not casas[1].cartao.Parent then return nil end
        local contagem, cores = {}, {}
        for _, filho in ipairs(casas[1].cartao.Parent:GetChildren()) do
            if filho:IsA("GuiObject") and filho.Visible then
                local c = corDe(filho)
                cores[filho] = c
                contagem[c] = (contagem[c] or 0) + 1
            end
        end
        local unica
        for _, casa in ipairs(casas) do
            if contagem[cores[casa.cartao] or ""] == 1 then
                if unica then return nil end
                unica = casa
            end
        end
        return unica
    end

    local function painelAberto(painel)
        return painel and painel.Parent ~= nil and Utils.naTela(painel)
    end

    local function botaoNoCanto(painel)
        local pos, tam = painel.AbsolutePosition, painel.AbsoluteSize
        local canto = Vector2.new(pos.X + tam.X, pos.Y)
        local melhor, menor = nil, math.huge
        for _, d in ipairs(painel:GetDescendants()) do
            if d:IsA("GuiButton") and Utils.naTela(d) then
                local texto = Utils.normalizar(Utils.textoDe(d))
                if texto == "" or texto == "x" then
                    local centro = d.AbsolutePosition + d.AbsoluteSize / 2
                    local perto = (canto.X - centro.X) < tam.X * 0.15 and (centro.Y - canto.Y) < tam.Y * 0.15
                    local distancia = (centro - canto).Magnitude
                    if perto and distancia < menor then melhor, menor = d, distancia end
                end
            end
        end
        return melhor
    end

    local function acharX(painel)
        return Utils.acharBotao(painel, { "X", "✕", "×", "Close", "Fechar" }, { "close", "exit", "fechar", "xbutton" })
            or botaoNoCanto(painel)
    end

    local function fotoPainel(painel)
        local partes = { tostring(painel.AbsolutePosition), tostring(painel.AbsoluteSize), tostring(Utils.visivel(painel)) }
        local atual = painel
        while atual and not atual:IsA("LayerCollector") do
            if atual:IsA("CanvasGroup") then table.insert(partes, string.format("%.2f", atual.GroupTransparency)) end
            local escala = atual:FindFirstChildWhichIsA("UIScale")
            if escala then table.insert(partes, string.format("%.2f", escala.Scale)) end
            atual = atual.Parent
        end
        return table.concat(partes, "|")
    end

    local function tituloDoPainel(painel)
        for _, d in ipairs(painel:GetDescendants()) do
            if d:IsA("TextLabel") and Config.TITULOS_LISTA_CASAS[string.lower(Utils.limpar(d.Text))] then return d end
        end
        return nil
    end

    local function painelFechado(painel, titulo)
        if not painelAberto(painel) then return true end
        return titulo ~= nil and (not titulo.Parent or not Utils.naTela(titulo))
    end

    local function fecharPainel(painel)
        if not painel then return true end
        local titulo = tituloDoPainel(painel)
        if painelFechado(painel, titulo) then return true end

        local um, nomeApp, app = appDoPainel(painel)
        if um then
            consertarBotoes(app)
            pcall(um.set_app_visibility, nomeApp, false)
            if esperar(function() return painelFechado(painel, titulo) end, 2) then
                Utils.limparSelecao(painel)
                return true
            end
        end

        local anterior, parado = nil, 0
        for _ = 1, 10 do
            local agora = fotoPainel(painel) .. "#" .. Utils.assinatura(painel)
            if agora == anterior then
                parado += 1
                if parado >= 2 then break end
            else
                parado = 0
            end
            anterior = agora
            task.wait(0.1)
        end

        for tentativa = 1, 2 do
            if painelFechado(painel, titulo) then break end
            local x = acharX(painel)
            if not x then
                Utils.aviso("não achei o X do painel " .. painel:GetFullName())
                break
            end
            if semClique(x) and not (app and consertarBotoes(app) > 0) then
                Casa.listaTravada = true
                Casa.naoRepetir = true
                Utils.log("o X da lista não tem mais função de clique (o jogo travou a lista)", "aviso")
                break
            end
            local foto = fotoPainel(painel)
            local ok = Utils.clicar(x, painel, function()
                return painelFechado(painel, titulo) or fotoPainel(painel) ~= foto
            end, 1.2, tentativa == 1 and 2 or 1)
            esperar(function() return painelFechado(painel, titulo) end, ok and 2 or 0.5)
            Utils.limparSelecao(painel)
        end
        Utils.limparSelecao(painel)
        if not painelFechado(painel, titulo) then
            Utils.aviso("não consegui fechar o painel " .. painel:GetFullName())
            return false
        end
        return true
    end

    local deixeiHomesAberta = false

    local function abrirListaHomes(espera)
        deixeiHomesAberta = false
        if App.Popups and App.Popups.resolverRecebido then pcall(App.Popups.resolverRecebido) end
        local painel, lista = App.Scanner.acharPainel()
        if not lista then
            if not Casa.abrirMenu(espera) then
                Utils.setStatus("Não consegui abrir a caixa de correio", "aviso")
                return nil
            end
            local trocar = botao(S.TEXTO_TROCAR_CASA)
            if trocar then
                apertarItem(trocar)
            else
                Utils.apertarTecla(S.TECLA_TROCAR_CASA)
            end
            local achado = esperar(function()
                local p, l = App.Scanner.acharPainel()
                return l and { p, l } or nil
            end, 4)
            painel, lista = achado and achado[1], achado and achado[2]
        end
        if not lista then
            Utils.setStatus("A lista HOMES não abriu", "aviso")
            return nil
        end
        local casas = App.Scanner.lerCartoes(lista)
        if #casas == 0 then
            Utils.setStatus("Não achei as casinhas na lista HOMES", "aviso")
            return nil
        end
        task.wait(0.2)
        return painel, lista, casas
    end

    local function alvoDe(nome)
        for _, c in ipairs(E.todasAsCasas) do
            if c.nome == nome then
                return { nome = c.nome, nomeOriginal = c.nomeOriginal or c.nome, tipo = c.tipoCasa }
            end
        end
        return { nome = nome, nomeOriginal = (string.gsub(nome, "%s*%(%d+%)$", "")), tipo = nil }
    end

    local function candidatasDe(casas, alvo)
        local base = Utils.normalizar(alvo.nomeOriginal or alvo.nome)
        local lista = {}
        for _, c in ipairs(casas) do
            if Utils.normalizar(c.nomeOriginal or c.nome) == base then table.insert(lista, c) end
        end
        return lista
    end

    local function nomeNoPainel(painel)
        for _, d in ipairs(painel:GetDescendants()) do
            if d:IsA("TextBox") and Utils.naTela(d) and Utils.limpar(d.Text) ~= "" then return Utils.limpar(d.Text) end
        end
        return nil
    end
    local function mostrando(painel, casa)
        local nome = nomeNoPainel(painel)
        if not nome then return nil end
        return Utils.normalizar(nome) == Utils.normalizar(casa.nome)
    end

    local function escolherNoPainel(painel, casas, casa)
        if selecionada(casas) == casa and mostrando(painel, casa) ~= false then return true end
        for _ = 1, 2 do
            local antes = Utils.assinatura(painel)
            local function foi()
                local m = mostrando(painel, casa)
                if m ~= nil then return m end
                return selecionada(casas) == casa or Utils.assinatura(painel) ~= antes
            end
            Utils.clicar(casa.cartao, painel, foi, 1.5, 2)
            esperar(foi, 1.5)
            task.wait(0.2)
            if mostrando(painel, casa) ~= false then return true end
        end
        Utils.log("toquei na '" .. casa.nome .. "' mas o painel continua mostrando '" .. tostring(nomeNoPainel(painel)) .. "'", "aviso")
        return false
    end

    local function casaMarcada()
        for nome in pairs(E.casasSelecionadas) do return nome end
        return nil
    end

    local function verificarCasa(alvo)
        local painel, _, casas = abrirListaHomes()
        if not painel then return nil end
        local candidatas = candidatasDe(casas, alvo)
        if #candidatas == 0 then
            fecharPainel(painel)
            return nil, casas
        end
        local aVenda = false
        for i, casa in ipairs(candidatas) do
            if not escolherNoPainel(painel, casas, casa) then
                fecharPainel(painel)
                task.wait(1)
                local p2, _, c2 = abrirListaHomes()
                local casa2 = p2 and candidatasDe(c2, alvo)[i]
                if not casa2 or not escolherNoPainel(p2, c2, casa2) then
                    fecharPainel(p2)
                    return nil, casas
                end
                painel, casas, casa = p2, c2, casa2
            end
            if vendaNaTela(painel) then
                aVenda = true
                break
            end
        end
        fecharPainel(painel)
        return aVenda, casas
    end

    local function descobrirAVenda()
        local painel, _, casas = abrirListaHomes()
        if not painel then return nil end

        local atual = selecionada(casas)
        if atual and vendaNaTela(painel) then
            fecharPainel(painel)
            return atual, casas
        end
        for i, casa in ipairs(casas) do
            Utils.setStatus(string.format("Olhando casa %d de %d: %s", i, #casas, casa.nome), "espera")
            if casa.cartao.Parent and Utils.naTela(casa.cartao) then
                escolherNoPainel(painel, casas, casa)
                if vendaNaTela(painel) then
                    local agora = selecionada(casas)
                    if agora == nil or agora == casa then
                        fecharPainel(painel)
                        return casa, casas
                    end
                end
            end
        end
        fecharPainel(painel)
        return nil, casas
    end

    function Casa.conferirVenda()
        if ocupado then return nil end
        ocupado = true
        local alvo = casaMarcada()
        local ok, a, b
        if alvo then
            Utils.trabalhando()
            ok, a, b = pcall(verificarCasa, alvoDe(alvo))
        else
            Utils.trabalhando()
            ok, a, b = pcall(descobrirAVenda)
        end
        ocupado = false
        if not ok then
            Utils.aviso("conferir: " .. tostring(a))
            Utils.setStatus("Erro ao conferir a venda (veja Registro)", "erro")
            return nil
        end

        local casas = b
        if casas and #casas > 0 and not alvo then E.todasAsCasas = casas end

        if alvo then
            if a == true then
                Utils.setStatus("'" .. alvo .. "' está à venda ✅", "ok")
            elseif a == false then
                Utils.setStatus("'" .. alvo .. "' NÃO está à venda", "erro")
            else
                Utils.setStatus("Não achei '" .. alvo .. "' na lista HOMES", "aviso")
            end
            return a
        end

        if a then
            E.casasSelecionadas = { [a.nome] = true }
            Utils.setStatus("Casa à venda: " .. a.nome .. " (marcada na lista)", "ok")
        elseif casas then
            Utils.setStatus("Nenhuma casa mostrou 'Unlist from Trade'", "aviso")
        end
        Utils.EstadoMudou:Fire()
        return a
    end

    local function listarCasaAtual(espera)
        if not Casa.abrirMenu(espera) then
            Utils.setStatus("A caixa de correio não abriu. Chegue perto dela e aperte E.", "aviso")
            return false
        end

        if botao(S.TEXTO_DESLISTAR) and not botao(S.TEXTO_LISTAR_CASA) then
            Utils.setStatus("A casa atual já está à venda (aparece Unlist from Trade)", "ok")
            return true
        end

        local itemListar = esperar(function() return botao(S.TEXTO_LISTAR_CASA) end, 2)
        if not itemListar then
            Utils.setStatus("O menu abriu, mas não achei List for Trade", "aviso")
            return false
        end

        task.wait(0.15)
        local ok, metodo = apertarItem(itemListar)
        if ok then
            confirmarDialogo(2, nil, function() return botao(S.TEXTO_DESLISTAR) ~= nil end)
            Casa.modeloVendido = modeloDaCasa(Casa.acharPlaca())
            Utils.setStatus("Casa atual à venda (" .. tostring(metodo) .. ")", "ok")
        else
            Utils.aviso(string.format("List for Trade não respondeu: %s [%s] texto=%q",
                itemListar:GetFullName(), itemListar.ClassName, Utils.textoDe(itemListar)))
            Utils.setStatus("Achei o List for Trade, mas nem a tecla nem o clique funcionaram (veja Registro)", "erro")
        end
        return ok
    end

    local function localizarCasa(painel, lista, casas, alvo)
        local candidatas = candidatasDe(casas, alvo)
        if #candidatas == 0 then return nil end
        if #candidatas == 1 then return candidatas[1] end
        if not alvo.tipo then
            local ordem = tonumber(string.match(alvo.nome, "%((%d+)%)%s*$")) or 1
            return candidatas[math.min(ordem, #candidatas)]
        end
        local jaAVenda
        for _, c in ipairs(candidatas) do
            escolherNoPainel(painel, casas, c)
            local lido = App.Scanner.lerTipo(painel, lista, c.nomeOriginal)
            if lido and Utils.normalizar(lido) == Utils.normalizar(alvo.tipo) then return c, lido end
            if not lido and vendaNaTela(painel) then jaAVenda = jaAVenda or c end
        end
        return jaAVenda
    end

    local function pertoDaCasa()
        local _, raiz = personagem()
        local placa = Casa.acharPlaca()
        if not raiz or not placa then return false end
        return (raiz.Position - placa.posicao).Magnitude <= S.DISTANCIA_MAX_ANDAR
    end

    local function esperarCasaParada(maximo)
        Utils.setStatus("Esperando o jogo terminar de te mudar de casa...", "espera")
        local ate = os.clock() + maximo
        local ultimo, desde = false, os.clock()
        while os.clock() < ate do
            local placa = Casa.acharPlaca()
            local modelo = placa and modeloDaCasa(placa) or nil
            if modelo ~= ultimo then ultimo, desde = modelo, os.clock() end
            if modelo and os.clock() - desde >= 2.5 then return true end
            task.wait(0.3)
        end
        return false
    end

    local function prepararCasa(alvo)
        if os.clock() - (Casa.ultimoTradeEm or -1e9) < 45 then esperarCasaParada(15) end
        Casa.listaTravada = false
        local painel, lista, casas = abrirListaHomes()
        if not painel then return false end
        local _, _, appLista = appDoPainel(painel)
        if appLista then consertarBotoes(appLista) end

        Utils.setStatus("Procurando a casa '" .. alvo.nome .. "'" .. (alvo.tipo and (" (" .. alvo.tipo .. ")") or "") .. "...", "espera")
        local marcadaAoAbrir = selecionada(casas)
        local casa, lido = localizarCasa(painel, lista, casas, alvo)
        if not casa then
            local nomes = {}
            for _, c in ipairs(casas) do table.insert(nomes, c.nome) end
            Utils.setStatus("Não achei '" .. alvo.nome .. "'" .. (alvo.tipo and (" (" .. alvo.tipo .. ")") or "")
                .. " na lista HOMES (tem: " .. table.concat(nomes, ", ") .. ")", "erro")
            fecharPainel(painel)
            return false
        end
        Casa.ultimaEntrega = { alvo = alvo, antes = #candidatasDe(casas, alvo) }
        if not escolherNoPainel(painel, casas, casa) then
            Utils.log("a lista não respondeu: fechando e abrindo de novo", "aviso")
            fecharPainel(painel)
            task.wait(1)
            local p2, l2, c2 = abrirListaHomes()
            local casa2 = p2 and localizarCasa(p2, l2, c2, alvo)
            if casa2 then
                if appDoPainel(p2) then consertarBotoes(select(3, appDoPainel(p2))) end
                painel, lista, casas, casa = p2, l2, c2, casa2
            end
        end
        if not mostrando(painel, casa) and not escolherNoPainel(painel, casas, casa) then
            fecharPainel(painel)
            Casa.naoRepetir = true
            Utils.setStatus("Toquei na '" .. casa.nome .. "' na lista, mas o painel continuou mostrando outra casa. "
                .. TEXTO_LISTA_TRAVADA, "erro")
            return false
        end
        tipoAtual = lido or alvo.tipo or tipoAtual

        if vendaNaTela(painel) then
            fecharPainel(painel)
            Utils.setStatus("'" .. casa.nome .. "' já está à venda ✅", "ok")
            return true
        end

        local listarAqui = Utils.acharBotao(painel, S.TEXTO_LISTAR_CASA)
        if listarAqui and Utils.clicar(listarAqui, painel) then
            confirmarDialogo(2, nil, function() return vendaNaTela(painel) end)
            if esperar(function() return vendaNaTela(painel) end, 3) then
                fecharPainel(painel)
                Utils.setStatus("'" .. casa.nome .. "' à venda ✅", "ok")
                return true
            end
        end

        local mudar = Utils.acharBotao(painel, S.TEXTO_MUDAR_PARA_CASA)
        if mudar and semClique(mudar) then
            esperar(function() return not semClique(mudar) end, 6)
            if semClique(mudar) then
                Casa.listaTravada = true
                Casa.naoRepetir = true
                fecharPainel(painel)
                Utils.setStatus("O Go! da lista não está funcionando. " .. TEXTO_LISTA_TRAVADA, "erro")
                return false
            end
        end
        if mudar then
            Utils.setStatus("Indo para a casa '" .. casa.nome .. "' (Go!)...", "espera")
            local _, raiz = personagem()
            local antes = raiz and raiz.Position
            local placaAntes = Casa.acharPlaca()
            local modeloAntes = modeloDaCasa(placaAntes)
            local chaveAntes = chaveDaCasa(placaAntes)

            local resposta = false
            local conexaoModelo
            if modeloAntes then
                conexaoModelo = modeloAntes.AncestryChanged:Connect(function(_, pai)
                    if not pai then resposta = true end
                end)
            end
            local ultimaBusca = 0
            local function trocou()
                if resposta then return true end
                local _, r = personagem()
                if r and antes and (r.Position - antes).Magnitude > 15 then resposta = true end
                if modeloAntes and not modeloAntes.Parent then resposta = true end
                if not resposta and os.clock() - ultimaBusca > 0.5 then
                    ultimaBusca = os.clock()
                    local placa = Casa.acharPlaca()
                    if placa and (modeloDaCasa(placa) ~= modeloAntes or chaveDaCasa(placa) ~= chaveAntes) then
                        resposta = true
                    end
                end
                return resposta
            end

            if casaAtual and bateImpressao(casaAtual) == false then casaAtual = nil end

            local precisaTrocar
            if casaAtual then
                precisaTrocar = not mesmaCasa(casaAtual, alvo)
            else
                precisaTrocar = marcadaAoAbrir ~= casa
            end

            local mesmoTipoAgora = pareceMesmoTipo(modeloAntes and modeloAntes.Name, lido or alvo.tipo)
            local certezaQueEsta = casaAtual and not precisaTrocar
            local pareceQueEsta = not casaAtual and mesmoTipoAgora == true
            if (certezaQueEsta or pareceQueEsta) and marcadaAoAbrir == casa and bateImpressao(alvo) ~= false then
                if conexaoModelo then conexaoModelo:Disconnect() end
                fecharPainel(painel)
                placaGuardada = nil
                goFalhouPara = nil
                Utils.setStatus("Você já está na '" .. casa.nome .. "'. Indo pôr à venda...", "espera")
                return "mudou", false
            end

            local tipoDiferente = pareceMesmoTipo(modeloAntes and modeloAntes.Name, lido or alvo.tipo) == false

            local apertou, _, disparos = Utils.clicar(mudar, painel, trocou, tipoDiferente and 6 or 3, 2)
            if not apertou then esperar(trocou, tipoDiferente and 8 or 3) end
            if conexaoModelo then conexaoModelo:Disconnect() end
            task.wait(0.2)
            if Utils.cancelarDialogoPerigoso() then
                Casa.naoRepetir = true
                Utils.setStatus("Algo deu errado no Go! (apareceu janela de vender). Cancelei e parei.", "erro")
                return false
            end
            local confirmado = trocou()
            confirmarDialogo(confirmado and 0 or 1, { "move", "change", "go to" })
            if not confirmado then confirmado = trocou() end
            if Utils.cancelarDialogoPerigoso() then
                Casa.naoRepetir = true
                Utils.setStatus("Apareceu janela de vender depois do Go!. Cancelei e parei.", "erro")
                return false
            end

            if not fecharPainel(painel) and Casa.listaTravada then
                Utils.setStatus(TEXTO_LISTA_TRAVADA, "erro")
                return false
            end
            placaGuardada = nil
            local jaEstaNela, bate = false, nil
            if not confirmado and precisaTrocar then
                bate = bateImpressao(alvo)
                jaEstaNela = (disparos or 0) > 0 and bate ~= false and S.CONFERIR_VENDA
                if bate == false then
                    Utils.log("Go! não mudou nada e a casa em que estou NÃO é a '" .. casa.nome .. "' (modelo/tamanho diferentes)", "aviso")
                end
            end

            if confirmado then
                casaAtual, goFalhouPara = { nomeOriginal = alvo.nomeOriginal or alvo.nome, tipo = lido or alvo.tipo }, nil
                Utils.setStatus("Casa trocada para '" .. casa.nome .. "'. Indo pôr à venda...", "espera")
            elseif jaEstaNela then
                goFalhouPara = nil
                Utils.setStatus("O Go! não mudou nada: você já deve estar na '" .. casa.nome .. "'. Vou pôr à venda e conferir...", "espera")
            elseif precisaTrocar and goFalhouPara ~= alvo.nome then
                goFalhouPara = alvo.nome
                if bate == false then
                    Utils.setStatus("Apertei o Go! da '" .. casa.nome .. "', mas o jogo não trocou e você está em OUTRA casa. "
                        .. "Parei para não pôr a casa errada à venda. Tente de novo (ou saia e entre no jogo).", "erro")
                elseif not S.CONFERIR_VENDA then
                    Utils.setStatus("Apertei o Go! da '" .. casa.nome .. "', mas a casa não trocou. Parei para não pôr outra casa à venda. "
                        .. "Ligue 'Conferir após listar' nos Ajustes para eu seguir quando você já estiver nela.", "erro")
                else
                    Utils.setStatus("Não consegui apertar o Go! da '" .. casa.nome .. "'. Parei para não pôr outra casa "
                        .. "à venda. Tente de novo (ou saia e entre no jogo).", "erro")
                end
                return false
            else
                if bate == false then impressoes[chaveImpressao(alvo)] = nil end
                goFalhouPara = nil
                Utils.setStatus("'" .. casa.nome .. "' já parece ser a casa atual. Indo pôr à venda...", "espera")
            end
            return "mudou", confirmado
        end

        App.Mapeador.mapearObjeto(painel, "PAINEL HOMES (" .. casa.nome .. ")", "samhub_mapa_homes.txt")
        Utils.setStatus("Não achei como colocar '" .. casa.nome .. "' à venda nesse painel. Mapa copiado: me mande.", "erro")
        fecharPainel(painel)
        return false
    end

    local function listar(pedido)
        local alvo
        if pedido then
            alvo = { nome = pedido.casa, nomeOriginal = pedido.nomeOriginal or pedido.casa, tipo = pedido.tipo }
        else
            local marcada = casaMarcada()
            if not marcada then
                Utils.setStatus("Marque na lista qual casa vai vender", "aviso")
                return false
            end
            alvo = alvoDe(marcada)
        end
        local nomeAlvo = alvo.nome

        local resultado, goConfirmado = prepararCasa(alvo)
        if resultado == true then return true end
        if resultado ~= "mudou" then return false end

        task.wait(0.3)
        placaGuardada = nil
        if not pertoDaCasa() then
            Utils.setStatus("Fui para '" .. nomeAlvo .. "', mas estou longe da casa. Toque na caixa de correio: eu continuo sozinho 📮", "aviso")
        end

        if not listarCasaAtual(S.ESPERA_SAIR_CASA) then return false end
        if goConfirmado and not S.CONFERIR_VENDA then lembrarImpressao(casaAtual) end

        if not S.CONFERIR_VENDA then return true end
        task.wait(0.5)
        local aVenda = verificarCasa(alvo)
        if aVenda == nil then
            task.wait(2)
            aVenda = verificarCasa(alvo)
        end
        if aVenda == nil then
            Casa.naoRepetir = true
            if Casa.listaTravada then
                Utils.setStatus("Listei a casa atual, mas não consegui conferir se é a '" .. nomeAlvo .. "'. " .. TEXTO_LISTA_TRAVADA
                    .. " Antes de entregar, confira qual casa está à venda.", "erro")
            else
                Utils.setStatus("Listei a casa atual, mas não consegui conferir se é a '" .. nomeAlvo .. "'. "
                    .. "Confira no jogo qual casa está à venda e aperte ATIVAR de novo.", "erro")
            end
            return false
        end
        if aVenda == true then
            casaAtual = { nomeOriginal = alvo.nomeOriginal or alvo.nome, tipo = alvo.tipo or tipoAtual }
            lembrarImpressao(casaAtual)
            Utils.setStatus("'" .. nomeAlvo .. "' à venda ✅", "ok")
            return true
        end
        casaAtual = nil
        Casa.naoRepetir = true
        Utils.setStatus("Listei, mas '" .. nomeAlvo .. "' não aparece como à venda: a casa atual era outra. "
            .. "Tire ela da venda (Unlist) e tente de novo.", "erro")
        return false
    end

    function Casa.listarParaTroca(pedido)
        if ocupado then return false end
        ocupado = true
        Casa.naoRepetir, Casa.ultimoMotivo = false, nil
        Utils.trabalhando()
        local ok, resultado = pcall(listar, pedido)
        ocupado = false
        if not ok then
            Utils.aviso("casa: " .. tostring(resultado))
            Utils.setStatus("Erro ao colocar a casa à venda (veja Registro)", "erro")
            Casa.ultimoMotivo = "erro interno ao pôr à venda"
            return false
        end
        if not resultado and E.statusTipo ~= "ok" then Casa.ultimoMotivo = E.status end
        return resultado
    end

    Casa.ultimaEntrega = nil

    local function tirarDaLista(alvo)
        local function mesmoTipo(c)
            return not alvo.tipo or not c.tipoCasa or Utils.normalizar(c.tipoCasa) == Utils.normalizar(alvo.tipo)
        end
        local lista, escolhido = E.todasAsCasas, nil
        for i, c in ipairs(lista) do
            if c.nome == alvo.nome and mesmoTipo(c) then escolhido = i break end
        end
        if not escolhido then
            local base = Utils.normalizar(alvo.nomeOriginal or alvo.nome)
            for i, c in ipairs(lista) do
                if Utils.normalizar(c.nomeOriginal or c.nome) == base and mesmoTipo(c) then escolhido = i break end
            end
        end
        if escolhido then
            E.casasSelecionadas[lista[escolhido].nome] = nil
            table.remove(lista, escolhido)
            Utils.EstadoMudou:Fire()
        end
    end

    local function tituloHomesNaTela()
        for _, d in ipairs(PlayerGui:GetDescendants()) do
            if d:IsA("TextLabel") and Config.TITULOS_LISTA_CASAS[string.lower(Utils.limpar(d.Text))] and Utils.naTela(d) then
                return d
            end
        end
        return nil
    end

    local function fecharPeloTitulo(titulo)
        local quadro = titulo.Parent
        for _ = 1, 6 do
            if not quadro or quadro:IsA("LayerCollector") then break end
            if Utils.acharBotao(quadro, { "X", "✕", "×", "Close", "Fechar" }, { "close", "exit", "fechar", "xbutton" }) then
                return fecharPainel(quadro)
            end
            quadro = quadro.Parent
        end
        return false
    end

    local function conferirEntrega(alvo, antes, manterAberto)
        local nome = alvo.nomeOriginal or alvo.nome
        local velho = Casa.modeloVendido
        Casa.modeloVendido = nil
        if velho and velho.Parent then
            Utils.setStatus("Esperando o jogo te mudar de casa (a '" .. nome .. "' foi entregue)...", "espera")
            esperar(function() return not velho.Parent end, 12)
        end
        esperarCasaParada(10)
        task.wait(1)
        local painel, _, casas = abrirListaHomes(6)
        if not painel then
            local titulo = tituloHomesNaTela()
            if titulo then
                fecharPeloTitulo(titulo)
                tirarDaLista(alvo)
                return true, "'" .. nome .. "' saiu da lista (não sobrou nenhuma casa)"
            end
            return nil, "a lista MY HOMES não abriu"
        end

        local depois = #candidatasDe(casas, alvo)
        local function saiu() return depois == 0 or (antes ~= nil and depois < antes) end
        for _ = 1, 2 do
            if saiu() then break end
            task.wait(1.5)
            local p, l = App.Scanner.acharPainel()
            if not l then break end
            painel = p
            depois = #candidatasDe(App.Scanner.lerCartoes(l), alvo)
        end

        local ok = saiu()
        if ok and manterAberto then
            deixeiHomesAberta = true
        else
            fecharPainel(painel)
        end
        if ok then
            tirarDaLista(alvo)
            return true, "'" .. nome .. "' saiu da lista MY HOMES"
        end
        if antes == nil then
            return nil, string.format("ainda tem %d casa(s) '%s' na lista (não sei quantas tinha antes)", depois, nome)
        end
        return false, "'" .. nome .. "' ainda aparece na lista MY HOMES"
    end

    function Casa.conferirEntrega(nomeMarcado, manterAberto)
        casaAtual = nil
        local info = Casa.ultimaEntrega
        Casa.ultimaEntrega = nil
        local alvo, antes
        if info and (not nomeMarcado or info.alvo.nome == nomeMarcado) then
            alvo, antes = info.alvo, info.antes
        elseif nomeMarcado then
            alvo = alvoDe(nomeMarcado)
            local n = #candidatasDe(E.todasAsCasas, alvo)
            if n > 0 then antes = n end
        end
        if not alvo then return nil, "não sei qual casa foi entregue" end
        if ocupado then return nil, "estava fazendo outra coisa" end

        ocupado = true
        Utils.trabalhando()
        Utils.setStatus("Trade feito! Conferindo se '" .. (alvo.nomeOriginal or alvo.nome) .. "' saiu da lista MY HOMES...", "espera")
        local ok, r1, r2 = pcall(conferirEntrega, alvo, antes, manterAberto)
        ocupado = false
        if not ok then
            Utils.aviso("conferir entrega: " .. tostring(r1))
            return nil, "erro ao conferir (veja Registro)"
        end
        return r1, r2
    end

    function Casa.fecharHomesSeDeixei()
        if not deixeiHomesAberta or ocupado then return end
        deixeiHomesAberta = false
        local painel = App.Scanner.acharPainel()
        if painel then pcall(fecharPainel, painel) end
    end

    function Casa.diagnostico()
        local _, raiz = personagem()
        local placa = placaRapida()
        local salva = posicaoSalva(placa)
        local posObj = Casa.acharCaixaPorObjeto(placa)
        local tamanhos = 0
        for _ in pairs(type(S.CAIXAS) == "table" and S.CAIXAS or {}) do tamanhos += 1 end
        return {
            objeto = posObj ~= nil,
            distanciaObjeto = (posObj and raiz) and distanciaXZ(raiz.Position, posObj) or nil,
            candidatos = #candidatosMail(placa),
            placa = placa ~= nil,
            distanciaPlaca = (placa and raiz) and distanciaXZ(raiz.Position, placa.posicao) or nil,
            chave = placa and chaveDaCasa(placa) or nil,
            tamanhos = tamanhos,
            salva = salva ~= nil,
            distanciaSalva = (salva and raiz) and distanciaXZ(raiz.Position, salva) or nil,
            botaoE = Casa.botaoEVisivel(),
            menuAberto = menuAberto() ~= nil,
        }
    end

    function Casa.mapear()
        local _, raiz = personagem()
        local linhas = {}
        local function add(...) table.insert(linhas, string.format(...)) end
        local function v(p) return p and string.format("(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z) or "nil" end

        add("Você: %s", v(raiz and raiz.Position))
        local placa = Casa.acharPlaca()
        if placa then
            add("Placa: %s presa em %s [%s]", placa.placa:GetFullName(), placa.peca:GetFullName(), placa.peca.ClassName)
            add("  peça em %s · aparece em %s", v(placa.referencia.Position), v(placa.posicao))
            local modelo = modeloDaCasa(placa)
            add("  modelo da casa: %s", modelo and modelo:GetFullName() or "nil")
        else
            add("Placa: não achei")
        end
        add("Tamanho da casa atual: %s", placa and chaveDaCasa(placa) or "?")
        for chave, o in pairs(type(S.CAIXAS) == "table" and S.CAIXAS or {}) do
            add("  caixa aprendida para %s: (%.1f, %.1f, %.1f) %s", chave, o.x or 0, o.y or 0, o.z or 0, tostring(o.tipo or ""))
        end

        local a = S.CAIXA_OBJETO
        add("Objeto da caixa aprendido: %s", type(a) == "table" and (a.avo .. " > " .. a.pai .. " > " .. a.nome .. " [" .. a.classe .. "]") or "nenhum")
        local posObj, obj = Casa.acharCaixaPorObjeto(placa)
        add("  achado nesta casa: %s %s", obj and obj:GetFullName() or "não", v(posObj))
        add("Peças com 'mail' perto da casa:")
        for _, c in ipairs(candidatosMail(placa)) do add("  %s [%s] em %s", c.obj:GetFullName(), c.obj.ClassName, v(c.pos)) end

        add("Botões E encontrados:")
        table.clear(candidatosE)
        coletarE(true)
        for label in pairs(candidatosE) do
            local tela = label:FindFirstAncestorWhichIsA("LayerCollector")
            local alvo = tela and tela:IsA("BillboardGui") and (tela.Adornee or tela.Parent)
            add("  %s · tela %s · ligado %s · preso em %s %s", label:GetFullName(),
                tela and tela.ClassName or "?", tostring(tela and tela.Enabled and Utils.visivel(label)),
                alvo and alvo:GetFullName() or "-", v(posicaoDe(alvo)))
        end

        local saida = "===== SAMHUB: MAPA DA CAIXA DE CORREIO =====\n" .. table.concat(linhas, "\n")
        print(saida)
        local copiou = Utils.copiar(saida)
        Utils.salvarTexto("samhub_mapa_caixa.txt", saida)
        Utils.setStatus("Mapa da caixa" .. (copiou and " copiado: cole no chat" or " salvo em samhub_mapa_caixa.txt"), "info")
    end

    return Casa
end
