import SwiftUI

/// The floating Notability/GoodNotes-inspired tool dock above the page, matching ZenPDF for Windows (src/components/Toolbar.tsx).
struct ToolDock: View {
    @Bindable var model: DocumentModel
    @State private var showsColors = false
    @State private var showsPens = false
    @State private var showsShapes = false
    @State private var showsSizes = false
    @State private var lastShape: ToolType = .rect

    private static let shapes: [(tool: ToolType, symbol: String, label: String)] = [
        (.rect, "square", "Rectangle (R)"),
        (.circle, "circle", "Ellipse (O)"),
        (.line, "line.diagonal", "Line (L)"),
        (.arrow, "arrow.up.right", "Arrow (A)"),
    ]

    private var activeShape: (tool: ToolType, symbol: String, label: String)? {
        Self.shapes.first { $0.tool == model.activeTool }
    }

    private var shapeButtonSpec: (tool: ToolType, symbol: String, label: String) {
        activeShape ?? Self.shapes.first { $0.tool == lastShape } ?? Self.shapes[0]
    }

    // When an annotation is selected in Select mode, expose its color & thickness in the dock.
    private var selectedAnnotation: Annotation? {
        guard model.activeTool == .select else { return nil }
        return model.selectedAnnotation
    }

    private var effectiveTool: ToolType {
        guard let selected = selectedAnnotation else { return model.activeTool }
        return Self.toolType(for: selected.type)
    }

    private var effectiveColor: String {
        selectedAnnotation?.displayColor ?? model.activeColor
    }

    private var effectiveWidth: Double {
        guard let selected = selectedAnnotation else { return model.strokeWidth }
        switch selected.type {
        case .pen, .highlighter: return selected.width
        case .text: return selected.fontSize
        case .rect, .circle, .line, .arrow, .measure: return selected.strokeWidth
        case .cite: return model.strokeWidth
        }
    }

    private static func toolType(for type: AnnotationType) -> ToolType {
        switch type {
        case .pen: return .pen
        case .highlighter: return .highlighter
        case .text: return .text
        case .rect: return .rect
        case .circle: return .circle
        case .line: return .line
        case .arrow: return .arrow
        case .measure: return .measure
        case .cite: return .cite
        }
    }

    private func applyColor(_ hex: String) {
        if selectedAnnotation != nil {
            model.updateSelectedStyle(color: hex)
        } else {
            model.activeColor = hex
        }
    }

    private func applyWidth(_ width: Double) {
        if selectedAnnotation != nil {
            model.updateSelectedStyle(width: width)
        } else {
            model.strokeWidth = width
        }
    }

    var body: some View {
        HStack(spacing: 3) {
            tool(.select, "cursorarrow", "Select, move and resize (V). Double-click text to edit.")
            tool(.pan, "hand.raised", "Hand / Pan (or hold Space while dragging)")

            Hairline(vertical: true).padding(.horizontal, 4)

            penButton
            highlighterButton
            tool(.text, "textformat", "Text (T)")
            shapeButton
            tool(.measure, "ruler", "Ruler (M). Shift snaps to 45°.")
            tool(.cite, "quote.opening", "Citation (C). Mark a paragraph to add a footnote.")
            tool(.eraser, "eraser", "Eraser (E). Click or drag.", toneAccent: true)

            if selectedAnnotation != nil || effectiveTool.supportsColor || WidthSpec.forTool(effectiveTool) != nil {
                Hairline(vertical: true).padding(.horizontal, 4)
                quickColorStrip
                if let spec = WidthSpec.forTool(effectiveTool) {
                    sizePresetStrip(spec)
                }
                if effectiveTool == .measure { unitPicker }
            }

            Hairline(vertical: true).padding(.horizontal, 4)
            Button { model.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                .buttonStyle(ZenIconButtonStyle())
                .disabled(!model.canUndo)
                .help("Undo (⌘Z)")
            Button { model.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                .buttonStyle(ZenIconButtonStyle())
                .disabled(!model.canRedo)
                .help("Redo (⇧⌘Z)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .solidGlassSurface(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onChange(of: model.activeTool) { _, tool in
            if Self.shapes.contains(where: { $0.tool == tool }) {
                lastShape = tool
            }
        }
    }

    private func tool(_ tool: ToolType, _ symbol: String, _ help: String, toneAccent: Bool = false) -> some View {
        Button { model.activeTool = tool } label: { Image(systemName: symbol) }
            .buttonStyle(ZenIconButtonStyle(active: model.activeTool == tool, toneAccent: toneAccent))
            .help(help)
    }

    private var penButton: some View {
        let isActive = model.activeTool == .pen
        let penColor = Color(cssHex: model.color(for: .pen))
        return HStack(spacing: 0) {
            Button {
                if isActive { showsPens.toggle() } else { model.activeTool = .pen }
            } label: {
                ZStack(alignment: .bottom) {
                    Image(systemName: model.penType.symbol)
                        .padding(.bottom, 3)
                    Capsule()
                        .fill(penColor)
                        .frame(width: 14, height: 2)
                }
            }
            .buttonStyle(ZenIconButtonStyle(active: isActive))
            .help("Pen (P): \(model.penType.label). Click again for styles. Hold still to straighten.")

            Button { showsPens.toggle() } label: { Image(systemName: "chevron.down").font(.system(size: 8)) }
                .buttonStyle(ZenIconButtonStyle(width: 14))
                .help("Pen style")
                .popover(isPresented: $showsPens, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("PEN STYLE")
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(Color.zenInk3)
                            .padding(.horizontal, 8)
                            .padding(.top, 4)
                            .padding(.bottom, 2)
                        ForEach(PenType.allCases) { pen in
                            Button {
                                model.penType = pen
                                model.activeTool = .pen
                                showsPens = false
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: pen.symbol)
                                        .foregroundStyle(Color.zenInk)
                                        .frame(width: 18)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pen.label)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(Color.zenInk)
                                        Text(pen.hint)
                                            .font(.system(size: 11))
                                            .foregroundStyle(Color.zenInk3)
                                        PenPreviewStroke(type: pen, color: penColor)
                                            .frame(width: 100, height: 12)
                                    }
                                    Spacer(minLength: 8)
                                    if pen == model.penType {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(Color.zenAccent)
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(pen == model.penType ? Color.zenRaised.opacity(0.75) : .clear)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(6)
                    .frame(width: 248)
                }
        }
    }

    private var highlighterButton: some View {
        let hlColor = Color(cssHex: model.color(for: .highlighter))
        return Button { model.activeTool = .highlighter } label: {
            ZStack(alignment: .bottom) {
                Image(systemName: "highlighter")
                    .padding(.bottom, 3)
                Capsule()
                    .fill(hlColor.opacity(0.85))
                    .frame(width: 14, height: 2.5)
            }
        }
        .buttonStyle(ZenIconButtonStyle(active: model.activeTool == .highlighter))
        .help("Highlighter (H). Hold still to straighten.")
    }

    private var shapeButton: some View {
        let isActive = activeShape != nil
        return HStack(spacing: 0) {
            Button {
                if isActive { showsShapes.toggle() } else { model.activeTool = shapeButtonSpec.tool }
            } label: { Image(systemName: shapeButtonSpec.symbol) }
            .buttonStyle(ZenIconButtonStyle(active: isActive))
            .help(shapeButtonSpec.label)

            Button { showsShapes.toggle() } label: { Image(systemName: "chevron.down").font(.system(size: 8)) }
                .buttonStyle(ZenIconButtonStyle(width: 14))
                .help("Shapes")
                .popover(isPresented: $showsShapes, arrowEdge: .bottom) {
                    HStack(spacing: 3) {
                        ForEach(Self.shapes, id: \.tool) { shape in
                            Button {
                                model.activeTool = shape.tool
                                showsShapes = false
                            } label: { Image(systemName: shape.symbol) }
                                .buttonStyle(ZenIconButtonStyle(active: model.activeTool == shape.tool))
                                .help(shape.label)
                        }
                    }
                    .padding(6)
                }
        }
    }

    private var quickColorStrip: some View {
        let quick = quickColors(for: effectiveTool)
        let isCustom = !quick.contains { $0.hex == effectiveColor.lowercased() }
        return HStack(spacing: 6) {
            ForEach(quick, id: \.hex) { swatch in
                let selected = effectiveColor.lowercased() == swatch.hex
                Button { applyColor(swatch.hex) } label: {
                    Circle()
                        .fill(Color(cssHex: swatch.hex))
                        .overlay(Circle().strokeBorder(Color.zenLine, lineWidth: 0.75))
                        .overlay(
                            Circle()
                                .strokeBorder(Color.zenInk, lineWidth: 1.5)
                                .padding(-2.5)
                                .opacity(selected ? 1 : 0)
                        )
                        .frame(width: 15, height: 15)
                        .scaleEffect(selected ? 1.06 : 1)
                }
                .buttonStyle(.plain)
                .help(swatch.name)
            }

            Button { showsColors.toggle() } label: {
                if isCustom {
                    Circle()
                        .fill(Color(cssHex: effectiveColor))
                        .overlay(Circle().strokeBorder(Color.zenInk, lineWidth: 1.5).padding(-2))
                        .frame(width: 15, height: 15)
                } else {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .medium))
                }
            }
            .buttonStyle(ZenIconButtonStyle(active: isCustom, width: 26))
            .help("All colors & custom picker")
            .popover(isPresented: $showsColors, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("INK PALETTE")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Color.zenInk3)
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 8), count: 4), spacing: 8) {
                        ForEach(presetColors, id: \.hex) { color in
                            Button {
                                applyColor(color.hex)
                                showsColors = false
                            } label: {
                                Circle()
                                    .fill(Color(cssHex: color.hex))
                                    .overlay(Circle().strokeBorder(Color.zenLine, lineWidth: 1))
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.zenInk, lineWidth: 1.5)
                                            .padding(-3)
                                            .opacity(effectiveColor.lowercased() == color.hex ? 1 : 0)
                                    )
                                    .frame(width: 22, height: 22)
                            }
                            .buttonStyle(.plain)
                            .help(color.name)
                        }
                    }
                    ColorPicker("Custom color", selection: Binding(
                        get: { Color(cssHex: effectiveColor) },
                        set: { applyColor(NSColor($0).cssHex) }
                    ))
                    .font(.system(size: 12))
                    .foregroundStyle(Color.zenInk2)
                }
                .padding(12)
            }
        }
        .padding(.horizontal, 4)
    }

    private func dotDiameter(for value: Double, spec: WidthSpec) -> CGFloat {
        let t = (value - spec.min) / max(1, spec.max - spec.min)
        return CGFloat((4 + t * 10).rounded())
    }

    private func sizePresetStrip(_ spec: WidthSpec) -> some View {
        HStack(spacing: 2) {
            ForEach(spec.presets, id: \.self) { preset in
                let isSelected = abs(effectiveWidth - preset) < 0.01
                let d = dotDiameter(for: preset, spec: spec)
                Button { applyWidth(preset) } label: {
                    Group {
                        if effectiveTool == .text {
                            Text("\(Int(preset))")
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                        } else if effectiveTool == .highlighter {
                            RoundedRectangle(cornerRadius: 1.5)
                                .fill(isSelected ? Color(cssHex: effectiveColor).opacity(0.85) : Color.zenInk2)
                                .frame(width: max(4, d * 0.65), height: max(10, d + 4))
                                .rotationEffect(.degrees(-20))
                        } else {
                            let dotColor: Color = isSelected && effectiveColor.lowercased() != "#ffffff"
                                ? Color(cssHex: effectiveColor)
                                : (isSelected ? .zenInk : .zenInk2)
                            Circle()
                                .fill(dotColor)
                                .frame(width: d, height: d)
                        }
                    }
                    .frame(minWidth: 24, minHeight: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isSelected ? Color.zenRaised : .clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(isSelected ? Color.zenLine : .clear, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(.plain)
                .help("\(spec.label): \(preset.formatted()) \(spec.unit)")
            }

            Button { showsSizes.toggle() } label: {
                HStack(spacing: 2) {
                    Text("\(effectiveWidth.formatted(.number.precision(.fractionLength(0...1))))\(spec.unit)")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                    Image(systemName: "chevron.down").font(.system(size: 7))
                }
                .padding(.horizontal, 4)
            }
            .buttonStyle(ZenIconButtonStyle(width: 40))
            .help("Adjust \(spec.label.lowercased()) (\(spec.min.formatted())–\(spec.max.formatted()) \(spec.unit))")
            .popover(isPresented: $showsSizes, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(spec.label.uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(Color.zenInk3)
                        Spacer()
                        Text("\(effectiveWidth.formatted(.number.precision(.fractionLength(0...1)))) \(spec.unit)")
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundStyle(Color.zenInk)
                    }
                    Slider(value: Binding(
                        get: { min(spec.max, max(spec.min, effectiveWidth)) },
                        set: { applyWidth(($0 / spec.step).rounded() * spec.step) }
                    ), in: spec.min...spec.max)
                    .controlSize(.small)
                    .frame(width: 170)
                }
                .padding(12)
            }
        }
    }

    private var unitPicker: some View {
        Picker("Unit", selection: $model.measureUnit) {
            ForEach(MeasureUnit.allCases) { Text($0.rawValue).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .controlSize(.small)
        .frame(width: 96)
        .help("Measurement unit")
    }
}

private struct PenPreviewStroke: View {
    let type: PenType
    let color: Color

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            let h = size.height
            let w = size.width
            path.move(to: CGPoint(x: 2, y: h * 0.65))
            path.addCurve(
                to: CGPoint(x: w * 0.6, y: h * 0.45),
                control1: CGPoint(x: w * 0.22, y: h * 0.15),
                control2: CGPoint(x: w * 0.42, y: h * 0.85)
            )
            path.addCurve(
                to: CGPoint(x: w - 2, y: h * 0.5),
                control1: CGPoint(x: w * 0.78, y: h * 0.15),
                control2: CGPoint(x: w * 0.88, y: h * 0.65)
            )
            switch type {
            case .fountain:
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 3.0, lineCap: .butt))
            case .marker:
                ctx.stroke(path, with: .color(color.opacity(0.75)), style: StrokeStyle(lineWidth: 4.5, lineCap: .square))
            case .pencil:
                ctx.stroke(path, with: .color(color.opacity(0.55)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            case .dashed:
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .butt, dash: [6, 4]))
            case .ballpoint:
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
    }
}
