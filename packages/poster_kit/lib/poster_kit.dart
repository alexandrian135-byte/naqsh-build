/// Poster to folder icon: the engine, the six tools, and the editor screen.
///
/// The host app needs one import:
///
///   import 'package:poster_kit/poster_kit.dart';
///
/// then builds a [PosterDocument], a [MaskEditorController] and a
/// [PosterEditorController], and shows [PosterEditor].
library;

export 'src/editor/brush_mask.dart'
    show BrushMaskEditor, BrushMode, BrushStamp, MaskEditorController;
export 'src/model/document.dart' show CutoutData, PosterDocument;
export 'src/model/geometry.dart'
    show
        EdgeInsetsMargins,
        FaceFit,
        FolderShape,
        PopoutGeometry,
        PopoutMode,
        chooseMode,
        edgeCoverage,
        featherCoverage,
        isCutoutLimitedByTitle,
        popoutGeometry,
        shadowOffset;
export 'src/model/tools.dart'
    show
        BlendChoice,
        BlendSpec,
        ColorAdjustSpec,
        GradientFadeSpec,
        CreditSpec,
        InnerShadowSpec,
        LogoSpec,
        ShadowSpec,
        blendModeFor;
export 'src/pipeline/compose_plan.dart'
    show ComposePlan, LayerKind, PlannedLayer, buildPlan;
export 'src/pipeline/mask_source.dart'
    show
        EngineCutout,
        countShapes,
        cutoutFromMask,
        cutoutImageFrom,
        maskImage,
        prepareCutout;
export 'src/pipeline/pipeline.dart'
    show MeasuredFolder, autoFaceWindow, measureFace, popoutWindow;
export 'src/ui/l10n_ar.dart' show Ar;
export 'src/ui/poster_editor.dart'
    show EditorTool, PosterEditor, PosterEditorController;
export 'src/ui/poster_painter.dart' show PosterPainter;
export 'src/ui/tool_panels.dart' show ToolPanels;
