return function(App)
    local Config, Utils = App.Config, App.Utils
    local S, E = Config.SAMHUB, Config.Estado

    local Fila = {}
    Fila.Mudou = Utils.Sinal()

    local pedidos = {}
    local feitos = {}
    local rodando, pular = false, false
    local feitosNaRodada = 0

    local function avisar()
        Fila.Mudou:Fire()
    end

    function Fila.listar() return pedidos end
    function Fila.feitos() return feitos end
    function Fila.rodando() return rodando end
    function Fila.temProximo() return rodando and not pular and pedidos[2] ~= nil end

    function Fila.adicionar(nick, nomeCasa)
        nick = string.gsub(Utils.limpar(nick or ""), "^@", "")
        if nick == "" then return false, "Digite o @username do comprador" end
        if not nomeCasa then return false, "Marque a casa na lista" end
        for _, p in ipairs(pedidos) do
            if p.casa == nomeCasa then return false, "'" .. nomeCasa .. "' já está na fila" end
        end
        local info
        for _, c in ipairs(E.todasAsCasas) do
            if c.nome == nomeCasa then info = c end
        end
        table.insert(pedidos, {
            nick = nick,
            casa = nomeCasa,
            nomeOriginal = info and info.nomeOriginal or nomeCasa,
            tipo = info and info.tipoCasa or nil,
            estado = "esperando",
        })
        avisar()
        return true
    end

    local function site(p, estado, detalhe)
        if p and p.siteId and App.Site then App.Site.reportar(p, estado, detalhe) end
    end

    function Fila.adicionarSite(item)
        local nick = string.gsub(Utils.limpar(tostring(item.nick or "")), "^@", "")
        local casa = Utils.limpar(tostring(item.casa or ""))
        if not string.match(nick, "^[%w_]+$") or #nick < 3 or #nick > 20 then return false end
        if casa == "" or #casa > 40 then return false end
        for _, p in ipairs(pedidos) do
            if p.siteId == item.id then return false end
        end
        local info
        for _, c in ipairs(E.todasAsCasas) do
            if Utils.normalizar(c.nomeOriginal or c.nome) == Utils.normalizar(casa) then info = c break end
        end
        table.insert(pedidos, {
            nick = nick,
            casa = casa,
            nomeOriginal = casa,
            tipo = (type(item.tipo) == "string" and item.tipo ~= "" and string.sub(item.tipo, 1, 40))
                or (info and info.tipoCasa) or nil,
            estado = "esperando",
            siteId = item.id,
            pedidoSite = item.pedido,
            detalhe = item.pedido and ("site #" .. tostring(item.pedido)) or "site",
        })
        avisar()
        return true
    end

    function Fila.sincronizarSite(ativos)
        local saiu = {}
        for i = #pedidos, 1, -1 do
            local p = pedidos[i]
            if p.siteId and not ativos[p.siteId] then
                if not (rodando and i == 1) then
                    table.remove(pedidos, i)
                    table.insert(saiu, p.siteId)
                elseif p.estado == "entregando" and App.Trade.estado() == "ativo" and not App.Trade.emTrade() then
                    p.detalhe = "cancelado no site"
                    pular = true
                    table.insert(saiu, p.siteId)
                end
            end
        end
        if #saiu > 0 then avisar() end
        return saiu
    end

    function Fila.remover(i)
        local p = pedidos[i]
        if p and not (rodando and i == 1) then
            table.remove(pedidos, i)
            site(p, "pulado", "tirado da fila no script")
            avisar()
        end
    end

    function Fila.limpar()
        for i = #pedidos, 1, -1 do
            if not (rodando and i == 1) then site(table.remove(pedidos, i), "pulado", "fila limpa no script") end
        end
        avisar()
    end

    function Fila.pular()
        if rodando then pular = true end
    end

    function Fila.parar()
        if not rodando then return end
        rodando = false
        Utils.setStatus("Parando a fila...", "aviso")
    end

    local function concluir(p, estado, detalhe)
        p.estado, p.detalhe = estado, detalhe
        site(p, estado, detalhe)
        table.insert(feitos, 1, { nick = p.nick, casa = p.casa, estado = estado, hora = os.date("%H:%M") })
        while #feitos > 10 do table.remove(feitos) end
    end

    local function ativarEsperando(nick)
        local resposta
        App.Trade.ativar(nick, function(achou) resposta = achou end)
        local t = 0
        while resposta == nil and t < 20 do
            task.wait(0.2)
            t += 0.2
        end
        return resposta == true
    end

    local function entregar(p, repeticao)
        p.estado, p.detalhe = "entregando", nil
        p.esperandoTrade = false
        pular = false
        if not repeticao then site(p, "entregando") end
        avisar()
        Utils.setStatus(string.format("Fila %d/%d: '%s' para @%s%s", feitosNaRodada + 1, feitosNaRodada + #pedidos,
            p.casa, p.nick, repeticao and " (tentando de novo)" or ""), "espera")

        E.casasSelecionadas = { [p.casa] = true }
        Utils.EstadoMudou:Fire()

        if not ativarEsperando(p.nick) then
            return "erro", "comprador não encontrado", true
        end
        if S.LISTAR_AO_ATIVAR and not App.Casa.listarParaTroca(p) then
            App.Trade.desativar()
            local motivo = "não consegui pôr a casa à venda"
            if App.Casa.ultimoMotivo then motivo = motivo .. ": " .. App.Casa.ultimoMotivo end
            return "erro", motivo, not App.Casa.naoRepetir
        end
        Utils.setStatus(string.format("Fila: '%s' pronta. Esperando @%s mandar o trade...", p.casa, p.nick), "espera")

        p.esperandoTrade = true
        local resultado, problema
        local conexao = App.Trade.Terminou:Connect(function(r, _, p) resultado, problema = r, p end)
        while rodando and not pular and not resultado do
            task.wait(0.5)
        end
        conexao:Disconnect()

        if resultado == "conferir" then
            return "erro", "trade feito, mas " .. tostring(problema), false
        end
        if resultado then return "entregue" end
        App.Trade.desativar()
        if pular then return "pulado" end
        return nil
    end

    local function tentarUmaVez(p, repeticao)
        local ok, estado, detalhe, podeRepetir = pcall(entregar, p, repeticao)
        if not ok then
            Utils.aviso("fila: " .. tostring(estado))
            estado, detalhe, podeRepetir = "erro", "erro interno", not p.esperandoTrade
            pcall(App.Trade.desativar)
        end
        return estado, detalhe, podeRepetir
    end

    local function entregarComRepeticao(p)
        local tradeFeito = false
        local vigia = App.Trade.Terminou:Connect(function() tradeFeito = true end)
        local estado, detalhe, podeRepetir = tentarUmaVez(p, false)

        if estado == "erro" and podeRepetir and S.TENTAR_DE_NOVO and rodando and not pular
            and not tradeFeito and not App.Trade.emTrade() then
            Utils.log("1ª tentativa de '" .. p.casa .. "' falhou (" .. tostring(detalhe) .. "): tentando de novo", "aviso")
            Utils.setStatus("'" .. p.casa .. "': " .. tostring(detalhe) .. ". Tentando de novo em 5 s...", "aviso")
            if App.Popups then
                if S.AUTO_CASH_OUT then pcall(App.Popups.resolverCheque) end
                if S.NEGAR_VER_ITENS then pcall(App.Popups.resolverVerItens) end
                if S.NEGAR_EVENTO then pcall(App.Popups.resolverEvento) end
            end
            pcall(App.Casa.fecharHomesSeDeixei)
            local t = 0
            while t < 5 and rodando and not pular do
                task.wait(0.25)
                t += 0.25
            end
            if pular then
                estado, detalhe = "pulado", nil
            elseif not rodando then
                estado, detalhe = nil, nil
            elseif tradeFeito or App.Trade.emTrade() then
                detalhe = tostring(detalhe) .. " (não tentei de novo: começou um trade)"
            else
                local primeiro = detalhe
                estado, detalhe = tentarUmaVez(p, true)
                if estado == "erro" then
                    if detalhe ~= primeiro then Utils.log("1ª tentativa tinha dado: " .. tostring(primeiro), "aviso") end
                    detalhe = "tentei 2 vezes · " .. tostring(detalhe)
                end
            end
        end
        vigia:Disconnect()
        local tamanho = type(detalhe) == "string" and utf8.len(detalhe)
        if tamanho and tamanho > 190 then detalhe = string.sub(detalhe, 1, utf8.offset(detalhe, 188) - 1) .. "..." end
        return estado, detalhe
    end

    function Fila.iniciar()
        if App.Site and App.Site.configurado() and not App.Site.estado.liberado then
            Utils.notificar("Entre com sua conta do site para usar o SAMHUB.", "aviso")
            return
        end
        if rodando then return end
        if #pedidos == 0 then return Utils.setStatus("A fila está vazia", "aviso") end
        if App.Trade.estado() ~= "inativo" then
            return Utils.setStatus("Desative a entrega atual antes de iniciar a fila", "aviso")
        end
        rodando, feitosNaRodada = true, 0
        Utils.trabalhando()
        avisar()

        task.spawn(function()
            while rodando and pedidos[1] do
                local p = pedidos[1]
                local ok, estado, detalhe = pcall(entregarComRepeticao, p)
                if not ok then
                    Utils.aviso("fila: " .. tostring(estado))
                    estado, detalhe = "erro", "erro interno"
                end

                if estado == nil then
                    p.estado = "esperando"
                    break
                elseif estado == "erro" then
                    p.estado, p.detalhe = "erro", detalhe
                    site(p, "erro", detalhe)
                    rodando = false
                    Utils.setStatus("Fila parada: '" .. p.casa .. "' (" .. tostring(detalhe) .. ")", "erro")
                    break
                else
                    concluir(p, estado, detalhe)
                    table.remove(pedidos, 1)
                    feitosNaRodada += 1
                    avisar()
                    if estado == "entregue" then
                        Utils.setStatus("Fila: '" .. p.casa .. "' entregue para @" .. p.nick .. " ✅", "ok")
                    end
                    if pedidos[1] then task.wait(S.CONFERIR_ENTREGA and 1 or 3) end
                end
            end
            if rodando and not pedidos[1] then
                Utils.setStatus("Fila concluída! " .. feitosNaRodada .. " entrega(s) 🎉", "ok")
            end
            rodando = false
            pcall(App.Casa.fecharHomesSeDeixei)
            avisar()
        end)
    end

    return Fila
end
