/// Item fixtures (valid content, maths Year 7) for the Exam desk tests.
library;

Map<String, dynamic> _base(int n, String type) => {
  'id': 'exam.$n',
  'seq': n,
  'difficulty': 2,
  'type': type,
  'explanation': 'Worked answer $n.',
};

Map<String, dynamic> mcqItem(int n, {Map<String, dynamic>? figure}) => {
  ..._base(n, 'mcq'),
  'prompt': 'Question $n: what is 3 × 4?',
  'options': ['10', '11', '12', '13'],
  'correct': 2,
  'figure': ?figure,
};

/// A multiple choice question that needs a calculator.
Map<String, dynamic> calcItem(int n) => {...mcqItem(n), 'calculator': true};

Map<String, dynamic> twoItem(int n) => {
  ..._base(n, 'mcq'),
  'prompt': 'Which two numbers are square numbers?',
  'options': ['4', '6', '8', '9'],
  'correct': [0, 3],
};

Map<String, dynamic> numericItem(int n) => {
  ..._base(n, 'numeric'),
  'prompt': 'A plank is cut in half. How long is each half?',
  'answer': 2.5,
  'tolerance': 0.01,
  'unit': 'm',
  'figure': {
    'kind': 'data_table',
    'data': {
      'headers': ['Plank', 'Length (m)'],
      'rows': [
        ['Whole', 5],
      ],
    },
    'alt': 'A table: the whole plank is 5 m long.',
    'needed': true,
  },
};

Map<String, dynamic> clozeItem(int n) => {
  ..._base(n, 'cloze'),
  'text': 'Half of 14 is {{1}} and double 7 is {{2}}.',
  'gaps': {
    '1': ['7', 'seven'],
    '2': ['14', 'fourteen'],
  },
};

Map<String, dynamic> clozeChoicesItem(int n) => {
  ..._base(n, 'cloze'),
  'text': 'Three quarters is {{1}} than one half.',
  'gaps': {
    '1': ['greater'],
  },
  'choices': {
    '1': ['greater', 'less', 'equal'],
  },
};

Map<String, dynamic> categoryItem(int n) => {
  ..._base(n, 'category'),
  'prompt': 'Is each number even or odd?',
  'categories': ['Even', 'Odd'],
  'items': [
    {'text': '12', 'category': 'Even'},
    {'text': '7', 'category': 'Odd'},
    {'text': '30', 'category': 'Even'},
  ],
};

Map<String, dynamic> seriesItem(int n) => {
  ..._base(n, 'series'),
  'prompt': 'Order from smallest to largest.',
  'steps': ['0.05', '0.5', '0.55', '5'],
};

Map<String, dynamic> pairsItem(int n) => {
  ..._base(n, 'pairs'),
  'prompt': 'Match each fraction with its decimal.',
  'pairs': [
    {'left': 'one half', 'right': '0.5'},
    {'left': 'one quarter', 'right': '0.25'},
    {'left': 'one tenth', 'right': '0.1'},
  ],
};

/// One of each answer style, numbered 1 to 8.
List<Map<String, dynamic>> sampleItems() => [
  mcqItem(1),
  twoItem(2),
  numericItem(3),
  clozeItem(4),
  clozeChoicesItem(5),
  categoryItem(6),
  seriesItem(7),
  pairsItem(8),
];
