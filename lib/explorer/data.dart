const processor = 'AMD Ryzen 9 9900X';
const specs = <String, String>{
  'Architecture': 'Zen 5 (Granite Ridge)',
  'Compute': '12 cores / 24 threads',
  'Base clock': '4.4 GHz',
  'Boost clock': 'Up to 5.6 GHz',
  'L1 cache': '960 KB',
  'L2 cache': '12 MB',
  'L3 cache': '64 MB',
  'TDP': '120 W',
  'Max temperature': '95 °C',
  'Socket': 'AM5',
  'Memory': 'Up to DDR5-5600',
  'Expansion': 'PCIe 5.0',
  'Compute dies': 'TSMC 4 nm',
  'I/O die': 'TSMC 6 nm',
  'Integrated GPU': 'Radeon Graphics',
  'Launch': 'August 15, 2024',
  'US launch price': r'$499',
};

const specNotes = <String, String>{
  'Architecture': 'Zen 5 is the core architecture. Granite Ridge is AMD’s codename for this desktop processor family.',
  'Compute': 'Two compute dies (CCDs) each have six enabled cores. Each core supports two hardware threads.',
  'Boost clock': 'A single core can reach this peak in a short burst. The workload and cooling affect the clock speed.',
  'L1 cache':
      'Each of the 12 cores has 32 KB for instructions and 48 KB for data.',
  'L2 cache': 'Each core has 1 MB of private L2 for instructions and data.',
  'L3 cache':
      'Each CCD has its own 32 MB pool shared by its six enabled cores.',
  'TDP': 'Default thermal design power. The heat map shows simulated activity and has no watt or temperature scale.',
  'Max temperature':
      'Maximum operating temperature at the chip junction (Tjmax).',
  'Memory': 'AMD rates two modules at DDR5-5600 and four at DDR5-3600. These ratings apply to both single-rank and dual-rank modules.',
  'Expansion': '28 native PCIe lanes in total, 24 usable.',
};

const specSources = [
  (
    'AMD · Ryzen 9 9900X specifications',
    'Clocks, totals, thermal ratings, memory, PCIe and launch date',
    'https://www.amd.com/en/products/processors/desktops/ryzen/9000-series/amd-ryzen-9-9900x.html',
  ),
  (
    'AMD · Zen core architecture',
    'Maximum boost definition (GD-150)',
    'https://www.amd.com/en/technologies/zen-core.html',
  ),
  (
    'AMD · Zen 5 architecture slides',
    'Core resources and cache layout. AMD presentation at Hot Chips 2024.',
    'https://hc2024.hotchips.org/assets/program/conference/day2/24_HC2024.AMD.Cohen.Subramony.final.pdf',
  ),
  (
    'PC Gamer · Ryzen 9 9900X review',
    'Enabled cores per CCD and US launch price',
    'https://www.pcgamer.com/hardware/processors/amd-ryzen-9-9900x-review/',
  ),
];

enum Level { package, dies, ccd, io, core }

class Part {
  const Part(
    this.name,
    this.description,
    this.x,
    this.z,
    this.width,
    this.depth,
    this.color, {
    this.inside,
    this.repeat = 1,
    this.unitLabel,
  }) : assert(repeat == 1 || unitLabel != null);
  final String name, description;
  final double x, z, width, depth;
  final int color, repeat;
  final Level? inside;
  final String? unitLabel;

  String unitName(int index) => '${unitLabel!} ${index + 1}';
}

const blue = 0x5388ee,
    teal = 0x24b5aa,
    amber = 0xffaf49,
    indigo = 0x8076de,
    gray = 0xaab5c2;

const packageParts = [
  Part(
    'Heat spreader',
    'The metal lid spreads heat from the silicon dies to the cooler.',
    0,
    0,
    3.32,
    3.32,
    0xb4c2cf,
    inside: Level.dies,
  ),
  Part(
    'Substrate',
    'The layered circuit board routes signals and power between dies and socket.',
    -2.14,
    2.14,
    .3,
    .3,
    0x218e7e,
  ),
  Part(
    'AM5 contacts',
    'Gold pads underneath the package connect to pins in the AM5 socket.',
    1.464,
    1.464,
    .3,
    .3,
    amber,
  ),
];
const dies = [
  Part(
    'CCD 1',
    'This compute die contains six enabled Zen 5 cores and shared L3 cache.',
    -1,
    -1,
    1.8,
    1.28,
    blue,
    inside: Level.ccd,
  ),
  Part(
    'CCD 2',
    'The second compute die adds six enabled cores and its own L3 cache.',
    1,
    -1,
    1.8,
    1.28,
    blue,
    inside: Level.ccd,
  ),
  Part(
    'I/O die',
    'This die connects the compute dies to memory, graphics and external devices.',
    0,
    .8,
    3.25,
    1.65,
    teal,
    inside: Level.io,
  ),
];
final ccdParts = [
  for (int i = 0; i < 8; i++)
    Part(
      'Site ${i + 1}',
      i == 3 || i == 6
          ? 'Disabled core site. The positions of disabled sites are illustrative.'
          : 'Enabled Zen 5 core. Each core supports two hardware threads.',
      (i % 4 - 1.5) * 1.04,
      i < 4 ? -1.32 : 1.32,
      .95,
      1.28,
      i == 3 || i == 6 ? gray : blue,
      inside: i == 3 || i == 6 ? null : Level.core,
    ),
  const Part(
    '32 MB L3',
    'The six enabled cores on this CCD share the last-level cache.',
    0,
    0,
    4.08,
    1.1,
    amber,
  ),
];
const ioParts = [
  Part(
    'Memory controller',
    'The controller schedules reads and writes to DDR5 memory.',
    -1.05,
    -1.3,
    1.96,
    1.33,
    blue,
  ),
  Part(
    'PCIe',
    'PCI Express connects high-speed peripherals such as graphics cards and storage.',
    1.05,
    -1.3,
    1.96,
    1.33,
    indigo,
  ),
  Part(
    'Infinity Fabric',
    'The interconnect carries data between the compute dies and I/O resources.',
    0,
    0,
    4.06,
    .98,
    amber,
  ),
  Part(
    'Radeon iGPU',
    'The integrated Radeon graphics processor handles graphics and display output.',
    0,
    1.3,
    4.06,
    1.33,
    teal,
  ),
];
const coreParts = [
  Part(
    'Branch predictor',
    'Estimates which instructions to fetch next.',
    -1.02,
    -1.7,
    1.96,
    .58,
    blue,
  ),
  Part(
    '32 KB L1i',
    'The instruction cache keeps recently used instructions near the front end.',
    1.02,
    -1.7,
    1.96,
    .58,
    teal,
  ),
  Part(
    'Decoders',
    'Translate x86 instructions into internal operations.',
    -1.02,
    -.99,
    1.96,
    .59,
    blue,
  ),
  Part(
    'Op cache',
    'Reuses decoded operations to bypass repeated decoding.',
    1.02,
    -.99,
    1.96,
    .59,
    teal,
  ),
  Part(
    'Dispatch',
    'Routes operations to the queues serving execution units.',
    0,
    -.35,
    4,
    .43,
    indigo,
  ),
  Part(
    '6 ALUs',
    'Six arithmetic logic units perform integer arithmetic and logical operations.',
    -1.02,
    .34,
    1.96,
    .69,
    amber,
    repeat: 6,
    unitLabel: 'ALU',
  ),
  Part(
    '4 AGUs',
    'Four address generation units compute memory addresses.',
    1.02,
    .34,
    1.96,
    .69,
    amber,
    repeat: 4,
    unitLabel: 'AGU',
  ),
  Part(
    '512-bit FPU',
    'Executes floating-point and vector operations. The 512-bit data path supports AVX-512 instructions. Shorter vectors also use this unit.',
    -1.37,
    1.11,
    1.26,
    .62,
    indigo,
  ),
  Part(
    'Load/store',
    'Moves data between registers and the memory hierarchy.',
    .04,
    1.11,
    1.32,
    .62,
    blue,
  ),
  Part(
    '48 KB L1d',
    'The first-level data cache holds recently accessed data.',
    1.41,
    1.11,
    1.18,
    .62,
    teal,
  ),
  Part(
    '1 MB L2',
    'A private second-level cache supplies both instructions and data.',
    0,
    1.77,
    4,
    .45,
    teal,
  ),
];

List<Part> partsFor(Level level) => switch (level) {
  Level.package => packageParts,
  Level.dies => dies,
  Level.ccd => ccdParts,
  Level.io => ioParts,
  Level.core => coreParts,
};

// One instruction fetch after a miss, followed by example independent operations.
// Each phase describes the matching third of the animated close-up.
typedef Phase = (String, String);
typedef Stage = (String, String, List<Phase>);

const stages = <Stage>[
  (
    'RAM',
    'The instruction fetch missed L1, L2 and L3. The memory controller requests a 64-byte cache line from DDR5.',
    [
      (
        'Open the row',
        'The address selects a bank and row. In this example, the bank opens that row into its row buffer.',
      ),
      (
        'Select columns',
        'A read command selects the columns containing the requested bytes. The rest of the open row stays in the buffer.',
      ),
      (
        'Send a burst',
        'Data travels over the memory bus in a burst. The moving groups together represent one 64-byte line.',
      ),
    ],
  ),
  (
    'I/O die',
    'The memory controller collects the returning data and matches it to the outstanding read. The response must reach the core that requested it.',
    [
      (
        'Receive the burst',
        'The controller samples data on the DDR5 interface. The returning groups fill a response buffer.',
      ),
      (
        'Match the request',
        'Several reads can be outstanding. The highlighted entry shows which waiting request owns this response.',
      ),
      (
        'Route the line',
        'The controller forwards the data toward the requesting compute die. The next leg uses the on-package interconnect.',
      ),
    ],
  ),
  (
    'Infinity Fabric',
    'The I/O die sends the response across Infinity Fabric to the requesting CCD. The packets shown here are illustrative.',
    [
      (
        'Prepare the response',
        'The fabric associates the data with routing information so it can reach its destination.',
      ),
      (
        'Cross the link',
        'Watch the packets move from the I/O die to the compute die. Their number and spacing do not represent bus width or timing.',
      ),
      (
        'Receive on the CCD',
        'The destination accepts the pieces of the response. The waiting core can now receive the line.',
      ),
    ],
  ),
  (
    'L3',
    'The CCD shares 32 MB of L3. Its earlier lookup missed, so the returning line can head to L2 without first filling L3.',
    [
      (
        'Recall the miss',
        'The address identifies a cache set. No valid tag matched the requested line when the core looked here.',
      ),
      (
        'Forward the response',
        'Follow the moving line past the shared cache toward the requesting core. A memory return need not populate every cache.',
      ),
      (
        'Keep a displaced line',
        'L3 can hold data displaced from a private L2. The return arrow pointing left shows that separate possibility, which can help a later request.',
      ),
    ],
  ),
  (
    'L2',
    'The core’s private 1 MB L2 accepts the line. It can supply instruction bytes or data without another trip to RAM.',
    [
      (
        'Choose a slot',
        'The address selects a set. This example has a free slot, so the cache can use it without evicting another line.',
      ),
      (
        'Install the line',
        'The line fills the selected slot. Its tag records which memory address the bytes belong to.',
      ),
      (
        'Supply the front end',
        'The requested instruction bytes move toward L1. The copy in L2 can serve a later access.',
      ),
    ],
  ),
  (
    'L1',
    'The 32 KB L1 instruction cache receives the line. The fetch address selects the next bytes for the front end.',
    [
      (
        'Fill L1i',
        'The instruction line arrives in the core’s instruction cache. Loads and stores use the separate L1 data cache.',
      ),
      (
        'Use the offset',
        'The fetch address identifies a starting byte within the line. The outlined window marks the bytes needed next.',
      ),
      (
        'Feed the decoders',
        'The front end queues instruction bytes. This example follows the decode path instead of reusing previously decoded operations.',
      ),
    ],
  ),
  (
    'Decode',
    'The front end finds the boundaries of variable-length x86 instructions. Decoders turn them into internal operations for execution.',
    [
      (
        'Group the bytes',
        'x86 instructions can have different lengths. Each group represents an illustrative instruction in the fetched stream.',
      ),
      (
        'Decode operations',
        'One instruction can produce several micro-ops. Watch the middle group split into two pieces.',
      ),
      (
        'Rename and dispatch',
        'Register renaming assigns physical destinations. Dispatch sends operations to queues where they wait for their inputs.',
      ),
    ],
  ),
  (
    'Execute',
    'Schedulers issue ready micro-ops to available execution units. Independent integer and floating-point work can overlap.',
    [
      (
        'Check dependencies',
        'Ready operations light up. A third operation must wait for the integer result before it can use that value.',
      ),
      (
        'Issue in parallel',
        'The ALU performs an integer addition while the floating-point unit multiplies two independent values.',
      ),
      (
        'Wake a dependent',
        'The integer result becomes available to its consumer. That consumer can start even while other work is still running.',
      ),
    ],
  ),
  (
    'Write back',
    'Execution can finish out of order. Results reach physical registers before the core retires instructions in program order.',
    [
      (
        'Write the results',
        'The second operation finishes first and writes its result. It cannot retire while the older instruction is unfinished.',
      ),
      (
        'Track completion',
        'The reorder buffer tracks instruction completion in program order. Once the oldest result is ready, retirement can proceed.',
      ),
      (
        'Retire in order',
        'Follow the moving markers from oldest to youngest. Retirement commits the instructions’ effects in order and releases tracking entries.',
      ),
    ],
  ),
];
