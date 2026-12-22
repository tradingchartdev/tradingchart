import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'icons.dart';

/// A button of the drawing toolbar and the tools behind it.
typedef ToolFamily = ({String name, List<String> tools});

/// All built-in tools.
const toolFamilies = <ToolFamily>[
  (
    name: 'Lines',
    tools: [
      'trendLine',
      'ray',
      'infoLine',
      'extendedLine',
      'trendAngle',
      'horizontalLine',
      'horizontalRay',
      'verticalLine',
      'crossLine',
    ]
  ),
  (
    name: 'Channels',
    tools: [
      'parallelChannel',
      'regressionTrend',
      'flatTopBottom',
      'disjointChannel',
    ]
  ),
  (
    name: 'Pitchforks',
    tools: [
      'pitchfork',
      'schiffPitchfork',
      'modifiedSchiffPitchfork',
      'insidePitchfork',
    ]
  ),
  (
    name: 'Fibonacci',
    tools: [
      'fibRetracement',
      'fibExtension',
      'fibChannel',
      'fibTimeZones',
      'fibSpeedFan',
      'fibTrendTime',
      'fibCircles',
      'fibSpiral',
      'fibArcs',
      'fibWedge',
    ]
  ),
  (
    name: 'Gann',
    tools: ['gannBox', 'gannSquareFixed', 'gannSquare', 'gannFan']
  ),
  (
    name: 'Patterns',
    tools: [
      'xabcd',
      'cypher',
      'headAndShoulders',
      'abcd',
      'trianglePattern',
      'threeDrives',
      'elliottImpulse',
      'elliottCorrection',
      'elliottTriangle',
      'elliottDoubleCombo',
      'elliottTripleCombo',
    ]
  ),
  (
    name: 'Shapes',
    tools: [
      'brush',
      'highlighter',
      'rectangle',
      'rotatedRectangle',
      'ellipse',
      'circle',
      'triangle',
      'arc',
      'curve',
      'path',
      'polyline',
      'arrow',
    ]
  ),
  (
    name: 'Text',
    tools: [
      'text',
      'anchoredText',
      'note',
      'callout',
      'priceLabel',
      'flag',
      'signpost',
      'balloon',
    ]
  ),
  (
    name: 'Measure',
    tools: [
      'longPosition',
      'shortPosition',
      'priceRange',
      'dateRange',
      'datePriceRange',
    ]
  ),
  (name: 'Icons', tools: ['icon']),
];

/// English name of a built-in tool; an app's own tool shows its type.
String toolName(String type) => _names[type] ?? type;

const _names = {
  'trendLine': 'Trend line',
  'ray': 'Ray',
  'infoLine': 'Info line',
  'extendedLine': 'Extended line',
  'trendAngle': 'Trend angle',
  'horizontalLine': 'Horizontal line',
  'horizontalRay': 'Horizontal ray',
  'verticalLine': 'Vertical line',
  'crossLine': 'Cross line',
  'parallelChannel': 'Parallel channel',
  'regressionTrend': 'Regression trend',
  'flatTopBottom': 'Flat top or bottom',
  'disjointChannel': 'Disjoint channel',
  'pitchfork': 'Pitchfork',
  'schiffPitchfork': 'Schiff pitchfork',
  'modifiedSchiffPitchfork': 'Modified Schiff pitchfork',
  'insidePitchfork': 'Inside pitchfork',
  'fibRetracement': 'Fib retracement',
  'fibExtension': 'Fib extension',
  'fibChannel': 'Fib channel',
  'fibTimeZones': 'Fib time zones',
  'fibSpeedFan': 'Fib speed resistance fan',
  'fibTrendTime': 'Fib trend time',
  'fibCircles': 'Fib circles',
  'fibSpiral': 'Fib spiral',
  'fibArcs': 'Fib arcs',
  'fibWedge': 'Fib wedge',
  'gannBox': 'Gann box',
  'gannSquareFixed': 'Gann square fixed',
  'gannSquare': 'Gann square',
  'gannFan': 'Gann fan',
  'xabcd': 'XABCD pattern',
  'cypher': 'Cypher pattern',
  'headAndShoulders': 'Head and shoulders',
  'abcd': 'ABCD pattern',
  'trianglePattern': 'Triangle pattern',
  'threeDrives': 'Three drives pattern',
  'elliottImpulse': 'Elliott impulse (12345)',
  'elliottCorrection': 'Elliott correction (ABC)',
  'elliottTriangle': 'Elliott triangle (ABCDE)',
  'elliottDoubleCombo': 'Elliott double combo (WXY)',
  'elliottTripleCombo': 'Elliott triple combo (WXYXZ)',
  'brush': 'Brush',
  'highlighter': 'Highlighter',
  'rectangle': 'Rectangle',
  'rotatedRectangle': 'Rotated rectangle',
  'ellipse': 'Ellipse',
  'circle': 'Circle',
  'triangle': 'Triangle',
  'arc': 'Arc',
  'curve': 'Curve',
  'path': 'Path',
  'polyline': 'Polyline',
  'arrow': 'Arrow',
  'text': 'Text',
  'anchoredText': 'Anchored text',
  'note': 'Note',
  'callout': 'Callout',
  'priceLabel': 'Price label',
  'flag': 'Flag',
  'signpost': 'Signpost',
  'balloon': 'Balloon',
  'longPosition': 'Long position',
  'shortPosition': 'Short position',
  'priceRange': 'Price range',
  'dateRange': 'Date range',
  'datePriceRange': 'Date and price range',
  'icon': 'Icon',
};

/// The icon of [tool], drawn by the tool itself where that is readable.
class ToolIcon extends StatelessWidget {
  const ToolIcon(this.tool, {super.key, required this.color, this.size = 22});

  final DrawingTool tool;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => switch (_drawn[tool.type]) {
        final icon? => UiIcon(icon, color: color, size: size),
        null => DrawingToolIcon(
            tool: tool,
            anchors: _anchors[tool.type],
            color: color.toARGB32(),
            size: size),
      };
}

const _drawn = {
  'text': UiIcons.text,
  'anchoredText': UiIcons.anchoredText,
  'flag': UiIcons.flag,
  'icon': UiIcons.smile,
};

const _fork = [
  (time: 0.05, price: 0.5),
  (time: 0.4, price: 0.85),
  (time: 0.4, price: 0.15),
];
const _wave = [
  (time: 0.08, price: 0.35),
  (time: 0.16, price: 0.6),
  (time: 0.26, price: 0.72),
  (time: 0.36, price: 0.62),
  (time: 0.46, price: 0.42),
  (time: 0.56, price: 0.3),
  (time: 0.66, price: 0.34),
  (time: 0.76, price: 0.5),
  (time: 0.86, price: 0.72),
  (time: 0.94, price: 0.82),
];

/// Where [DrawingToolIcon]'s default zigzag does not look like the tool.
const _anchors = <String, List<Anchor>>{
  'horizontalRay': [(time: 0.2, price: 0.5)],
  'parallelChannel': [
    (time: 0.1, price: 0.4),
    (time: 0.9, price: 0.85),
    (time: 0.5, price: 0.25),
  ],
  'flatTopBottom': [
    (time: 0.1, price: 0.4),
    (time: 0.9, price: 0.9),
    (time: 0.5, price: 0.15),
  ],
  'disjointChannel': [
    (time: 0.1, price: 0.6),
    (time: 0.9, price: 0.9),
    (time: 0.9, price: 0.1),
  ],
  'pitchfork': _fork,
  'schiffPitchfork': _fork,
  'modifiedSchiffPitchfork': _fork,
  'insidePitchfork': _fork,
  'fibExtension': [
    (time: 0.05, price: 0.1),
    (time: 0.35, price: 0.55),
    (time: 0.5, price: 0.2),
  ],
  'fibChannel': [
    (time: 0.1, price: 0.1),
    (time: 0.9, price: 0.5),
    (time: 0.1, price: 0.5),
  ],
  'fibTimeZones': [(time: 0.05, price: 0.5), (time: 0.16, price: 0.5)],
  'fibTrendTime': [
    (time: 0.05, price: 0.2),
    (time: 0.25, price: 0.8),
    (time: 0.4, price: 0.4),
  ],
  'fibCircles': [(time: 0.5, price: 0.5), (time: 0.94, price: 0.5)],
  'fibSpiral': [(time: 0.5, price: 0.45), (time: 0.57, price: 0.45)],
  'fibArcs': [(time: 0.5, price: 0.1), (time: 0.5, price: 0.75)],
  'xabcd': [
    (time: 0.05, price: 0.2),
    (time: 0.25, price: 0.9),
    (time: 0.5, price: 0.4),
    (time: 0.7, price: 0.8),
    (time: 0.95, price: 0.1),
  ],
  'cypher': [
    (time: 0.05, price: 0.1),
    (time: 0.3, price: 0.6),
    (time: 0.45, price: 0.35),
    (time: 0.7, price: 0.9),
    (time: 0.95, price: 0.25),
  ],
  'abcd': [
    (time: 0.1, price: 0.15),
    (time: 0.4, price: 0.7),
    (time: 0.6, price: 0.4),
    (time: 0.9, price: 0.95),
  ],
  'headAndShoulders': [
    (time: 0.05, price: 0.1),
    (time: 0.2, price: 0.55),
    (time: 0.35, price: 0.3),
    (time: 0.5, price: 0.95),
    (time: 0.65, price: 0.3),
    (time: 0.8, price: 0.55),
    (time: 0.95, price: 0.1),
  ],
  'trianglePattern': [
    (time: 0.1, price: 0.9),
    (time: 0.2, price: 0.1),
    (time: 0.5, price: 0.7),
    (time: 0.6, price: 0.3),
  ],
  'threeDrives': [
    (time: 0.05, price: 0.1),
    (time: 0.2, price: 0.4),
    (time: 0.35, price: 0.25),
    (time: 0.5, price: 0.65),
    (time: 0.65, price: 0.45),
    (time: 0.8, price: 0.9),
    (time: 0.95, price: 0.7),
  ],
  'elliottImpulse': [
    (time: 0.05, price: 0.1),
    (time: 0.2, price: 0.4),
    (time: 0.35, price: 0.25),
    (time: 0.6, price: 0.8),
    (time: 0.75, price: 0.55),
    (time: 0.95, price: 0.95),
  ],
  'elliottCorrection': [
    (time: 0.1, price: 0.9),
    (time: 0.4, price: 0.3),
    (time: 0.6, price: 0.65),
    (time: 0.9, price: 0.1),
  ],
  'elliottTriangle': [
    (time: 0.05, price: 0.5),
    (time: 0.2, price: 0.9),
    (time: 0.4, price: 0.15),
    (time: 0.6, price: 0.75),
    (time: 0.78, price: 0.35),
    (time: 0.95, price: 0.6),
  ],
  'elliottDoubleCombo': [
    (time: 0.1, price: 0.8),
    (time: 0.4, price: 0.3),
    (time: 0.6, price: 0.75),
    (time: 0.9, price: 0.2),
  ],
  'elliottTripleCombo': [
    (time: 0.05, price: 0.9),
    (time: 0.25, price: 0.4),
    (time: 0.4, price: 0.7),
    (time: 0.6, price: 0.3),
    (time: 0.75, price: 0.6),
    (time: 0.95, price: 0.1),
  ],
  'brush': _wave,
  'highlighter': _wave,
  'rotatedRectangle': [
    (time: 0.2, price: 0.3),
    (time: 0.8, price: 0.7),
    (time: 0.62, price: 0.36),
  ],
  'ellipse': [(time: 0.06, price: 0.25), (time: 0.94, price: 0.75)],
  'circle': [(time: 0.5, price: 0.5), (time: 0.9, price: 0.5)],
  'arc': [
    (time: 0.1, price: 0.3),
    (time: 0.9, price: 0.3),
    (time: 0.5, price: 0.75),
  ],
  'curve': [
    (time: 0.1, price: 0.2),
    (time: 0.9, price: 0.2),
    (time: 0.6, price: 0.8),
  ],
  'polyline': [
    (time: 0.1, price: 0.2),
    (time: 0.35, price: 0.75),
    (time: 0.6, price: 0.35),
    (time: 0.9, price: 0.85),
  ],
  'note': [(time: 0.5, price: 0.2)],
  'callout': [(time: 0.12, price: 0.12), (time: 0.6, price: 0.65)],
  'priceLabel': [(time: 0.5, price: 0.3)],
  'signpost': [(time: 0.5, price: 0.08)],
  'balloon': [(time: 0.5, price: 0.25)],
  'longPosition': [
    (time: 0.1, price: 0.4),
    (time: 0.9, price: 0.92),
    (time: 0.9, price: 0.12),
  ],
  'shortPosition': [
    (time: 0.1, price: 0.6),
    (time: 0.9, price: 0.08),
    (time: 0.9, price: 0.88),
  ],
};
