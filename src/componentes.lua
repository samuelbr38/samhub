return function(App)
    local Tema = App.Tema
    local TweenService = game:GetService("TweenService")
    local UIS = game:GetService("UserInputService")
    local function soToque() return UIS.TouchEnabled and not UIS.MouseEnabled end

    local C = {}
    local BRANCO = Color3.new(1, 1, 1)

    function C.criar(classe, props, filhos)
        local obj = Instance.new(classe)
        for k, v in pairs(props or {}) do
            if k ~= "Parent" then obj[k] = v end
        end
        for _, filho in ipairs(filhos or {}) do
            filho.Parent = obj
        end
        if props and props.Parent then obj.Parent = props.Parent end
        return obj
    end

    function C.tween(obj, props, tempo)
        local tw = TweenService:Create(obj, TweenInfo.new(tempo or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
        tw:Play()
        return tw
    end

    function C.canto(raio)
        return C.criar("UICorner", { CornerRadius = UDim.new(0, raio or Tema.raio) })
    end

    function C.redondo()
        return C.criar("UICorner", { CornerRadius = UDim.new(1, 0) })
    end

    function C.borda(cor, espessura, transparencia)
        return C.criar("UIStroke", {
            Color = cor or Tema.borda,
            Thickness = espessura or 1,
            Transparency = transparencia or 0,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        })
    end

    function C.padding(cima, direita, baixo, esquerda)
        return C.criar("UIPadding", {
            PaddingTop = UDim.new(0, cima or 0),
            PaddingRight = UDim.new(0, direita or cima or 0),
            PaddingBottom = UDim.new(0, baixo or cima or 0),
            PaddingLeft = UDim.new(0, esquerda or direita or cima or 0),
        })
    end

    function C.lista(espaco)
        return C.criar("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, espaco or 6),
        })
    end

    function C.texto(props)
        local base = {
            BackgroundTransparency = 1,
            Font = Tema.fonte,
            TextSize = 11,
            TextColor3 = Tema.texto,
            TextXAlignment = Enum.TextXAlignment.Left,
        }
        for k, v in pairs(props) do base[k] = v end
        return C.criar("TextLabel", base)
    end

    function C.linha(pai, ordem, altura)
        return C.criar("Frame", {
            Parent = pai, LayoutOrder = ordem, BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, altura),
        })
    end

    function C.degrade(cor1, cor2, rotacao)
        return C.criar("UIGradient", { Color = ColorSequence.new(cor1, cor2), Rotation = rotacao or 90 })
    end

    function C.gradiente(rotacao)
        return C.degrade(Tema.rosa, Tema.lilas, rotacao or 45)
    end

    function C.gatinho(p)
        local s = p.Tamanho or 24
        local cor = p.Cor or Tema.lilas
        local z = p.ZIndex or 1
        local caixa = C.criar("Frame", {
            Parent = p.Parent, BackgroundTransparency = 1, Size = UDim2.new(0, s, 0, s),
            Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.zero, ZIndex = z,
        })
        local function px(f) return math.max(1, math.floor(s * f + 0.5)) end
        for _, x in ipairs({ 0.29, 0.71 }) do
            C.criar("Frame", {
                Parent = caixa, BackgroundColor3 = cor, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(x, 0, 0.32, 0), Size = UDim2.new(0, px(0.32), 0, px(0.32)), Rotation = 45, ZIndex = z,
            }, { C.canto(px(0.06)) })
        end
        local cabeca = C.criar("Frame", {
            Parent = caixa, BackgroundColor3 = cor, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 0, 0.8, 0), ZIndex = z + 1,
        }, { C.canto(px(0.32)) })
        local corOlho = p.CorOlho or Tema.texto
        for _, x in ipairs({ 0.3, 0.7 }) do
            C.criar("Frame", {
                Parent = cabeca, BackgroundColor3 = corOlho, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(x, 0, 0.45, 0), Size = UDim2.new(0, px(0.12), 0, px(0.16)), ZIndex = z + 2,
            }, { C.redondo() })
        end
        for _, x in ipairs({ 0.16, 0.84 }) do
            C.criar("Frame", {
                Parent = cabeca, BackgroundColor3 = Tema.rosa, BackgroundTransparency = 0.55, BorderSizePixel = 0,
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, 0.66, 0),
                Size = UDim2.new(0, px(0.14), 0, px(0.09)), ZIndex = z + 2,
            }, { C.redondo() })
        end
        C.criar("Frame", {
            Parent = cabeca, BackgroundColor3 = Tema.rosa, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.64, 0), Size = UDim2.new(0, px(0.12), 0, px(0.08)), ZIndex = z + 2,
        }, { C.redondo() })
        return caixa
    end

    function C.card(p)
        local filhos = { C.canto(Tema.raio), C.borda(Tema.borda, 1, 0), C.padding(10, 12, 10, 12) }
        if p.Lista ~= false then table.insert(filhos, C.lista(p.Espaco or 6)) end
        return C.criar("Frame", {
            Parent = p.Parent, BackgroundColor3 = Tema.painel, Size = p.Size or UDim2.new(1, 0, 1, 0),
            Position = p.Position or UDim2.new(), LayoutOrder = p.LayoutOrder or 0,
        }, filhos)
    end

    function C.cabecalho(pai, ordem, _, texto)
        local linha = C.linha(pai, ordem, 16)
        C.criar("Frame", {
            Parent = linha, BackgroundColor3 = Tema.rosa, BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(0, 6, 0, 6),
        }, { C.redondo() })
        C.texto({
            Parent = linha, Text = texto, Position = UDim2.new(0, 12, 0, 0),
            Size = UDim2.new(1, -12, 1, 0), Font = Tema.fonteForte, TextSize = 12, TextColor3 = Tema.texto,
        })
        return linha
    end

    function C.info(pai, ordem, rotulo)
        local linha = C.linha(pai, ordem, 16)
        local bolinha = C.criar("Frame", {
            Parent = linha, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 1, 0.5, 0),
            Size = UDim2.new(0, 7, 0, 7), BackgroundColor3 = Tema.apagado,
        }, { C.redondo() })
        C.texto({
            Parent = linha, Text = rotulo, Position = UDim2.new(0, 14, 0, 0), Size = UDim2.new(0.48, -14, 1, 0),
            TextSize = 10, TextColor3 = Tema.suave, TextTruncate = Enum.TextTruncate.AtEnd,
        })
        local valor = C.texto({
            Parent = linha, Text = "-", Position = UDim2.new(0.48, 0, 0, 0), Size = UDim2.new(0.52, 0, 1, 0),
            TextSize = 10, Font = Tema.fonteMedia, TextXAlignment = Enum.TextXAlignment.Right,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        return function(texto, ok)
            valor.Text = tostring(texto)
            bolinha.BackgroundColor3 = (ok == true and Tema.verde) or (ok == false and Tema.vermelho) or Tema.apagado
        end
    end

    local function clarear(cor) return cor:Lerp(BRANCO, 0.12) end
    local function escurecer(cor) return cor:Lerp(Color3.new(0, 0, 0), 0.1) end

    local VARIANTES = {
        primario   = { fundo = Tema.rosa, texto = BRANCO },
        lilas      = { fundo = Tema.lilas, texto = BRANCO },
        secundario = { fundo = Tema.lilasClaro, texto = Tema.lilasEscuro },
        sucesso    = { fundo = Tema.verde, texto = BRANCO },
        perigo     = { fundo = Tema.vermelho, texto = BRANCO },
    }
    local function corDoTexto(fundo)
        if fundo == Tema.lilasClaro or fundo == Tema.painel2 or fundo == Tema.rosaClaro then return Tema.lilasEscuro end
        return BRANCO
    end

    function C.botao(p)
        local v = VARIANTES[p.Variante or "secundario"] or VARIANTES.secundario
        local botao = C.criar("TextButton", {
            Parent = p.Parent, Text = p.Texto, Size = p.Size, Position = p.Position or UDim2.new(),
            LayoutOrder = p.LayoutOrder or 0, BackgroundColor3 = v.fundo, AutoButtonColor = false,
            Font = Tema.fonteForte, TextSize = p.TextSize or 11, TextColor3 = v.texto,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, { C.canto(10) })
        botao:SetAttribute("CorBase", v.fundo)
        local escala = C.criar("UIScale", { Parent = botao })

        local function base() return botao:GetAttribute("CorBase") end
        local vez = 0
        local function normal()
            vez += 1
            C.tween(botao, { BackgroundColor3 = base() }, 0.08)
            C.tween(escala, { Scale = 1 }, 0.1)
        end
        botao.MouseEnter:Connect(function()
            if soToque() then return end
            C.tween(botao, { BackgroundColor3 = clarear(base()) })
        end)
        botao.MouseLeave:Connect(normal)
        botao.MouseButton1Down:Connect(function()
            vez += 1
            local minha = vez
            C.tween(botao, { BackgroundColor3 = escurecer(base()) }, 0.06)
            C.tween(escala, { Scale = 0.96 }, 0.06)
            task.delay(0.25, function()
                if vez == minha then normal() end
            end)
        end)
        botao.MouseButton1Up:Connect(normal)
        botao.MouseButton1Click:Connect(normal)
        botao:GetPropertyChangedSignal("Visible"):Connect(normal)
        botao.AncestryChanged:Connect(function() if botao.Parent then normal() end end)
        if p.OnClick then botao.MouseButton1Click:Connect(p.OnClick) end
        return botao
    end

    function C.pintar(botao, cor)
        botao:SetAttribute("CorBase", cor)
        botao.TextColor3 = corDoTexto(cor)
        C.tween(botao, { BackgroundColor3 = cor })
    end

    function C.sombra(pai, tamanho, posicao, ancora, raio)
        return C.criar("Frame", {
            Parent = pai, BackgroundColor3 = Tema.lilasEscuro, BackgroundTransparency = 0.88,
            AnchorPoint = ancora or Vector2.new(0.5, 0.5), Position = posicao,
            Size = tamanho + UDim2.new(0, 10, 0, 10), ZIndex = 0,
        }, { C.canto((raio or Tema.raio) + 5) })
    end

    function C.icone(p)
        local botao = C.criar("TextButton", {
            Parent = p.Parent, Text = p.Texto, AnchorPoint = p.AnchorPoint or Vector2.zero,
            Position = p.Position, Size = UDim2.new(0, 26, 0, 26), BackgroundColor3 = Tema.painel,
            AutoButtonColor = false, Font = Tema.fonteForte, TextSize = p.TextSize or 13, TextColor3 = Tema.suave,
        }, { C.redondo(), C.borda(Tema.bordaForte, 1, 0) })
        local corHover = p.CorHover or Tema.lilas
        local escala = C.criar("UIScale", { Parent = botao })
        local function normal()
            C.tween(botao, { BackgroundColor3 = Tema.painel, TextColor3 = Tema.suave })
            C.tween(escala, { Scale = 1 }, 0.1)
        end
        botao.MouseEnter:Connect(function()
            if soToque() then return end
            C.tween(botao, { BackgroundColor3 = Tema.hover, TextColor3 = corHover })
        end)
        botao.MouseLeave:Connect(normal)
        botao.MouseButton1Down:Connect(function()
            C.tween(escala, { Scale = 0.9 }, 0.06)
            task.delay(0.25, normal)
        end)
        botao.MouseButton1Click:Connect(normal)
        if p.OnClick then botao.MouseButton1Click:Connect(p.OnClick) end
        return botao
    end

    function C.input(p)
        local caixa = C.criar("TextBox", {
            Parent = p.Parent, Size = p.Size, Position = p.Position or UDim2.new(),
            LayoutOrder = p.LayoutOrder or 0, BackgroundColor3 = Tema.painel2, Text = "",
            PlaceholderText = p.Placeholder or "", Font = Tema.fonteMedia, TextSize = 11,
            TextColor3 = Tema.texto, PlaceholderColor3 = Tema.apagado,
            TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
        }, { C.canto(10), C.padding(0, 10, 0, p.Prefixo and 24 or 10) })
        local borda = C.borda(Tema.bordaForte)
        borda.Parent = caixa
        if p.Prefixo then
            C.texto({
                Parent = caixa, Text = p.Prefixo, Size = UDim2.new(0, 16, 1, 0), Position = UDim2.new(0, -17, 0, 0),
                Font = Tema.fonteForte, TextColor3 = Tema.lilas, TextXAlignment = Enum.TextXAlignment.Center,
            })
        end
        caixa.Focused:Connect(function()
            C.tween(borda, { Color = Tema.lilas, Thickness = 1.5 })
            C.tween(caixa, { BackgroundColor3 = Tema.painel })
        end)
        caixa.FocusLost:Connect(function()
            C.tween(borda, { Color = Tema.bordaForte, Thickness = 1 })
            C.tween(caixa, { BackgroundColor3 = Tema.painel2 })
        end)
        return caixa
    end

    function C.inputSenha(p)
        local caixa = C.input(p)
        local dica = caixa.PlaceholderText
        caixa.PlaceholderText = ""
        caixa.TextTransparency = 1
        local mascara = C.texto({
            Parent = caixa, Size = UDim2.new(1, 0, 1, 0), Font = Tema.fonteMedia, TextSize = 11,
            TextColor3 = Tema.apagado, Text = dica, ZIndex = caixa.ZIndex + 1,
        })
        local function desenhar()
            local n = utf8.len(caixa.Text) or #caixa.Text
            if n == 0 then
                mascara.Text, mascara.TextColor3 = dica, Tema.apagado
            else
                mascara.Text, mascara.TextColor3 = string.rep("•", math.min(n, 40)), Tema.texto
            end
        end
        caixa:GetPropertyChangedSignal("Text"):Connect(desenhar)
        desenhar()
        return caixa
    end

    local TRILHO_DESLIGADO = Color3.fromRGB(228, 220, 240)

    function C.toggle(p)
        local linha = C.linha(p.Parent, p.LayoutOrder, p.Descricao and 30 or 20)
        C.texto({
            Parent = linha, Text = p.Texto, Size = UDim2.new(1, -46, 0, 15), Font = Tema.fonteMedia,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        if p.Descricao then
            C.texto({
                Parent = linha, Text = p.Descricao, Position = UDim2.new(0, 0, 0, 15), Size = UDim2.new(1, -46, 0, 12),
                TextSize = 9, TextColor3 = Tema.suave, TextTruncate = Enum.TextTruncate.AtEnd,
            })
        end
        local trilho = C.criar("TextButton", {
            Parent = linha, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0, 36, 0, 20), BackgroundColor3 = TRILHO_DESLIGADO,
        }, { C.redondo() })
        local bolinha = C.criar("Frame", {
            Parent = trilho, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(0, 16, 0, 16),
            BackgroundColor3 = BRANCO,
        }, { C.redondo(), C.borda(Color3.fromRGB(215, 204, 232), 1, 0.3) })

        local valor = p.Valor == true
        local function desenhar(animar)
            local corTrilho = valor and Tema.lilas or TRILHO_DESLIGADO
            local posicao = valor and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
            if animar then
                C.tween(trilho, { BackgroundColor3 = corTrilho })
                C.tween(bolinha, { Position = posicao })
            else
                trilho.BackgroundColor3 = corTrilho
                bolinha.Position = posicao
            end
        end
        desenhar(false)
        trilho.MouseButton1Click:Connect(function()
            valor = not valor
            desenhar(true)
            if p.OnChange then p.OnChange(valor) end
        end)
        return linha
    end

    function C.stepper(p)
        local linha = C.linha(p.Parent, p.LayoutOrder, 24)
        C.texto({ Parent = linha, Text = p.Texto, Size = UDim2.new(1, -96, 1, 0), Font = Tema.fonteMedia })
        local caixa = C.criar("Frame", {
            Parent = linha, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0, 90, 0, 22), BackgroundColor3 = Tema.painel2,
        }, { C.redondo(), C.borda(Tema.bordaForte) })
        local rotulo = C.texto({
            Parent = caixa, Size = UDim2.new(1, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Center,
            Font = Tema.fonteMedia, TextSize = 10,
        })
        local valor = p.Valor
        local function mostrar() rotulo.Text = string.format("%.1f%s", valor, p.Sufixo or "") end
        local function mudar(delta)
            local novo = math.floor((valor + delta) / p.Passo + 0.5) * p.Passo
            valor = math.clamp(novo, p.Min, p.Max)
            mostrar()
            if p.OnChange then p.OnChange(valor) end
        end
        mostrar()
        for _, info in ipairs({ { "–", -p.Passo, UDim2.new(0, 0, 0, 0) }, { "+", p.Passo, UDim2.new(1, -24, 0, 0) } }) do
            local b = C.criar("TextButton", {
                Parent = caixa, Text = info[1], Position = info[3], Size = UDim2.new(0, 24, 1, 0),
                BackgroundTransparency = 1, Font = Tema.fonteForte, TextSize = 13, TextColor3 = Tema.lilas,
            })
            b.MouseButton1Click:Connect(function() mudar(info[2]) end)
        end
        return linha
    end

    local contadorToast = 0

    function C.toast(gui, texto, tipo)
        local cor = Tema.status[tipo] or Tema.lilas
        local area = gui:FindFirstChild("Toasts")
        if not area then
            area = C.criar("Frame", {
                Name = "Toasts", Parent = gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), ZIndex = 60,
                Position = UDim2.new(0.5, 0, 0, 76), Size = UDim2.new(0, 270, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
            }, {
                C.criar("UIListLayout", {
                    SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5),
                    HorizontalAlignment = Enum.HorizontalAlignment.Center,
                }),
            })
        end
        contadorToast += 1
        local cards = {}
        for _, f in ipairs(area:GetChildren()) do
            if f:IsA("Frame") then table.insert(cards, f) end
        end
        table.sort(cards, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
        while #cards >= 4 do table.remove(cards, 1):Destroy() end

        local card = C.criar("Frame", {
            Parent = area, LayoutOrder = contadorToast, BackgroundColor3 = Tema.painel,
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        }, { C.canto(12), C.borda(cor, 1, 0.6), C.padding(9, 12, 9, 28) })
        local ponto = C.criar("Frame", {
            Parent = card, BackgroundColor3 = cor, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, -14, 0.5, 0), Size = UDim2.new(0, 8, 0, 8),
        }, { C.redondo() })
        local rotulo = C.texto({
            Parent = card, Text = texto, TextWrapped = true, TextTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Font = Tema.fonteMedia, TextSize = 10,
        })
        local escala = C.criar("UIScale", { Parent = card, Scale = 0.9 })
        C.tween(escala, { Scale = 1 }, 0.18)
        C.tween(rotulo, { TextTransparency = 0 }, 0.18)
        task.delay(4.5, function()
            if not card.Parent then return end
            C.tween(card, { BackgroundTransparency = 1 }, 0.3)
            C.tween(rotulo, { TextTransparency = 1 }, 0.3)
            C.tween(ponto, { BackgroundTransparency = 1 }, 0.3)
            local contorno = card:FindFirstChildOfClass("UIStroke")
            if contorno then C.tween(contorno, { Transparency = 1 }, 0.3) end
            C.tween(escala, { Scale = 0.92 }, 0.3)
            task.wait(0.3)
            if card.Parent then card:Destroy() end
        end)
    end

    return C
end
