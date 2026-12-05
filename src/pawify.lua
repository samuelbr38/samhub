return function(App)
    local Utils = App.Utils

    local function criarControle(arquivo, nome, shim, matar)
        local Ctl = { nome = nome }
        Ctl.Mudou = Utils.Sinal()
        Ctl.estado = "parado"
        Ctl.erro = nil

        local function mudou(estado, erro)
            Ctl.estado, Ctl.erro = estado, erro
            Ctl.Mudou:Fire()
        end

        function Ctl.carregar()
            if App.Site.configurado() and not App.Site.estado.liberado then
                Utils.notificar("Entre com sua conta do site para usar o SAMHUB.", "aviso")
                return
            end
            if Ctl.estado == "carregando" or Ctl.estado == "ligado" then return end
            mudou("carregando")
            task.spawn(function()
                local ok, codigo = pcall(App.baixar, arquivo)
                if not ok or type(codigo) ~= "string" or #codigo < 1000 or string.find(codigo, "^404") then
                    return mudou("erro", "não baixou " .. arquivo .. " do GitHub: " .. tostring(codigo))
                end
                local env = (typeof(getgenv) == "function" and getgenv()) or _G
                env.__SAMHUB_RAYFIELD = shim.rayfield
                _G.__SAMHUB_RAYFIELD = shim.rayfield
                shim.limpar()
                shim.janela.unloaded = false
                local fn, err = loadstring(codigo, "=" .. nome)
                if not fn then return mudou("erro", arquivo .. " com erro: " .. tostring(err)) end
                local okRun, errRun = pcall(fn)
                if not okRun then return mudou("erro", nome .. " não iniciou: " .. tostring(errRun)) end
                Utils.setStatus(nome .. " carregado", "ok")
                mudou("ligado")
            end)
        end

        function Ctl.parar()
            pcall(matar)
            shim.limpar()
            mudou("parado")
        end

        return Ctl
    end

    local Pawify = {}
    Pawify.autofarm = criarControle("src/autofarm.lua", "AutoFarm", App.FarmShim, function()
        local h = _G.__PawifyPetFarm
        if type(h) == "table" and type(h.destroy) == "function" then h.destroy() end
    end)
    return Pawify
end
