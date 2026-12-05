return function(App)
    local Utils = App.Utils

    local function novoShim()
    local Shim = {}
    Shim.Mudou = Utils.Sinal()
    Shim.Popup = Utils.Sinal()
    Shim.Aviso = Utils.Sinal()
    Shim.abas = {}
    Shim.ordem = {}
    Shim.versao = 0
    Shim.selecionada = nil

    local deposito = Instance.new("Folder")
    deposito.Name = "SAMHUB_FarmDados"

    local function mexeu(e)
        Shim.versao = Shim.versao + 1
        if e and e.ouvintes then
            for _, f in ipairs(e.ouvintes) do pcall(f, e) end
        end
        Shim.Mudou:Fire()
    end

    local function novo(aba, tipo, props)
        local main = Instance.new("Frame")
        main.Name = tostring(tipo)
        main.Parent = deposito
        local e = { __type = tipo, main = main, aba = aba, ouvintes = {}, nome = tostring(props.name or props.Name or "") }
        table.insert(aba.elementos, e)
        Shim.versao = Shim.versao + 1
        return e
    end

    local function arredondar(v, passo)
        if not passo or passo <= 0 then return v end
        return math.floor(v / passo + 0.5) * passo
    end

    local rf

    local function criarAba(opcoes)
        local nome = tostring(opcoes.name or opcoes.Name or "?")
        local aba = { nome = nome, elementos = {} }
        function aba:Select() Shim.selecionada = self rf.selectedTab = self mexeu(nil) end

        function aba:CreateSection(p)
            local e = novo(self, "Section", p)
            local titulo = Instance.new("TextLabel")
            titulo.Text = e.nome
            titulo.Parent = e.main
            e.title = titulo
            Shim.ultimaSecao = e
            return e
        end

        function aba:CreateButton(p)
            local e = novo(self, "Button", p)
            e.callback = p.callback
            return e
        end

        function aba:CreateText(p)
            local e = novo(self, "Text", p)
            e.texto = tostring(p.text or "")
            function e:SetTitle(t) self.nome = tostring(t) mexeu(self) end
            function e:Set(t) self.texto = tostring(t) mexeu(self) end
            return e
        end

        function aba:CreateToggle(p)
            local e = novo(self, "Toggle", p)
            e.value = p.value == true
            e.descricao = p.description
            e.callback = p.callback
            function e:Set(v, silencioso)
                self.value = v == true
                mexeu(self)
                if not silencioso and self.callback then self.callback(self.value) end
            end
            return e
        end

        function aba:CreateInput(p)
            local e = novo(self, "Input", p)
            e.value = tostring(p.value or "")
            e.placeholder = p.placeholder or ""
            e.descricao = p.description
            e.callback = p.callback
            function e:Set(v, silencioso)
                self.value = tostring(v or "")
                mexeu(self)
                if not silencioso and self.callback then self.callback(self.value) end
            end
            return e
        end

        function aba:CreateSlider(p)
            local e = novo(self, "Slider", p)
            local faixa = p.range or { 0, 1 }
            e.min, e.max = tonumber(faixa[1]) or 0, tonumber(faixa[2]) or 1
            e.passo = tonumber(p.increment) or 1
            e.sufixo = p.suffix or ""
            e.value = tonumber(p.value) or e.min
            e.descricao = p.description
            e.callback = p.callback
            function e:Set(v, silencioso)
                v = tonumber(v)
                if not v then return end
                v = math.clamp(arredondar(v, self.passo), self.min, self.max)
                self.value = v
                mexeu(self)
                if not silencioso and self.callback then self.callback(self.value) end
            end
            return e
        end

        function aba:CreateDropdown(p)
            local e = novo(self, "Dropdown", p)
            e.opcoes = type(p.options) == "table" and p.options or {}
            e.value = type(p.value) == "table" and p.value or {}
            e.multiplo = p.multiSelect == true
            e.descricao = p.description
            e.callback = p.callback
            e._optionFrames = {}
            function e:Set(lista, silencioso)
                if type(lista) == "string" then lista = { lista } end
                self.value = type(lista) == "table" and lista or {}
                mexeu(self)
                if not silencioso and self.callback then self.callback(self.value) end
            end
            function e:Refresh(opcoes)
                self.opcoes = type(opcoes) == "table" and opcoes or {}
                mexeu(self)
            end
            return e
        end

        function aba:CreateStat(p)
            local e = novo(self, "Stat", p)
            e.value = p.value or 0
            e.prefixo, e.sufixo = p.prefix or "", p.suffix or ""
            function e:Set(v) self.value = v mexeu(self) end
            return e
        end

        function aba:CreateProgress(p)
            local e = novo(self, "Progress", p)
            local faixa = p.range or { 0, 100 }
            e.min, e.max = tonumber(faixa[1]) or 0, tonumber(faixa[2]) or 100
            e.value = tonumber(p.value) or 0
            function e:Set(v) self.value = tonumber(v) or self.value mexeu(self) end
            return e
        end

        return aba
    end

    rf = {
        main = Instance.new("Frame"),
        profile = Instance.new("Frame"),
        tabList = Instance.new("Frame"),
        layout = { footerHeight = 0 },
        elementsLayout = { Animated = true },
        settings = {},
        animating = false,
        hidden = false,
        unloaded = false,
        collapsedInteract = Instance.new("TextButton"),
    }
    rf.collapsedInteract.Parent = deposito
    rf.main.Parent, rf.profile.Parent, rf.tabList.Parent = deposito, deposito, deposito

    function rf:CreateTab(opcoes)
        local nome = tostring(opcoes.name or opcoes.Name or "?")
        local aba = Shim.abas[nome]
        if not aba then
            aba = criarAba(opcoes)
            Shim.abas[nome] = aba
            table.insert(Shim.ordem, aba)
            table.sort(Shim.ordem, function(a, b) return (a.ordemFixa or 100) < (b.ordemFixa or 100) end)
            aba.ordemFixa = tonumber(opcoes.customOrder) or 100
            table.sort(Shim.ordem, function(a, b)
                if a.ordemFixa == b.ordemFixa then return a.nome < b.nome end
                return a.ordemFixa < b.ordemFixa
            end)
        end
        return aba
    end

    function rf:Notify(p)
        Shim.Aviso:Fire(tostring(p.title or ""), tostring(p.content or ""))
    end

    function rf:Popup(p)
        Shim.Popup:Fire(p)
    end

    function rf:Connect(sinal, fn)
        local ok, conexao = pcall(function() return sinal:Connect(fn) end)
        local secao = Shim.ultimaSecao
        if secao and not secao.alternar and secao.title and secao.title:FindFirstChild("PawifySectionToggle") then
            secao.alternar = fn
        end
        return ok and conexao or nil
    end

    function rf:ConnectFor(_, sinal, fn)
        local ok, conexao = pcall(function() return sinal:Connect(fn) end)
        return ok and conexao or nil
    end

    function rf:Show() self.hidden = false Shim.Mudou:Fire() end
    function rf:Hide() self.hidden = true Shim.Mudou:Fire() end
    function rf:Unload() self.unloaded = true Shim.Mudou:Fire() end
    function rf:ChangeTheme() end
    function rf:SetLocale() end
    function rf:RegisterTranslations() end
    function rf:_applyWindowSize() end
    function rf:_applyRailWidth() end

    local janela = {}
    function janela:CreateWindow()
        return rf
    end

    Shim.rayfield = janela
    Shim.janela = rf

    function Shim.limpar()
        rf.unloaded = true
        Shim.abas, Shim.ordem, Shim.selecionada = {}, {}, nil
    end

    return Shim
    end

    return { novo = novoShim }
end
