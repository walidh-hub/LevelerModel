import {
  Button, Callout, Divider, Grid, H1, H2, Link, Row, Stack,
  Stat, Table, Text, TextInput, useCanvasState, useHostTheme,
} from "cursor/canvas";

// Studio autonomo: nessun collegamento al simulatore e nessun dato sperimentale
// nelle curve. La quadratura replica i 51 nodi trapezoidali del kernel MATLAB.
const xi = Array.from({ length: 51 }, (_, i) => -1 + i / 25);
function integral(values: number[]) {
  return values.reduce((s, v, i) => s + v * (i === 0 || i === 50 ? 0.5 : 1), 0) / 25;
}
function basis(order: number) {
  const raw = xi.map(x => order === 2 ? (3 * x * x - 1) / 2
    : order === 3 ? (5 * x ** 3 - 3 * x) / 2
    : (35 * x ** 4 - 30 * x * x + 3) / 8);
  // Solo la base analitica ipotizzata viene equilibrata. Non correggere cosi
  // un profilo misurato senza mostrarne l'alterazione all'utente.
  const mean = integral(raw) / 2;
  const slope = integral(raw.map((v, i) => v * xi[i])) / integral(xi.map(x => x * x));
  const balanced = raw.map((v, i) => v - mean - slope * xi[i]);
  return balanced.map(v => v / balanced[50]);
}
const bases = [basis(2), basis(3), basis(4)];
function numberFromInput(value: string) {
  return value.trim() === "" ? NaN : Number(value.replace(",", "."));
}
function small(value: number) {
  return Math.abs(value) < 1e-9 ? "≈ 0" : value.toPrecision(4);
}

function StressPlot({ stress, linear, thickness }: {
  stress: number[]; linear: number[]; thickness: number;
}) {
  const theme = useHostTheme();
  const extent = Math.max(25, ...stress.map(Math.abs), ...linear.map(Math.abs)) * 1.15;
  const x = (sigma: number) => 76 + (sigma + extent) / (2 * extent) * 460;
  const y = (depth: number) => 34 + (1 - depth) * 160;
  const path = (values: number[]) => values.map((v, i) => `${i ? "L" : "M"}${x(v)},${y(xi[i])}`).join(" ");
  return <svg viewBox="0 0 610 435" role="img"
    aria-label="Tensione longitudinale in MPa rispetto alla coordinata nello spessore in millimetri"
    style={{ width: "100%", maxWidth: 730, display: "block" }}>
    {[-1, -0.5, 0, 0.5, 1].map(v => <g key={`y${v}`}>
      <line x1={76} x2={536} y1={y(v)} y2={y(v)} stroke={theme.stroke.tertiary} />
      <text x={66} y={y(v) + 4} textAnchor="end" fontSize={12} fill={theme.text.secondary}>{(v * thickness / 2).toFixed(2)}</text>
    </g>)}
    {[-1, -0.5, 0, 0.5, 1].map(v => <g key={`x${v}`}>
      <line x1={x(v * extent)} x2={x(v * extent)} y1={34} y2={354} stroke={v === 0 ? theme.stroke.primary : theme.stroke.tertiary} />
      <text x={x(v * extent)} y={376} textAnchor="middle" fontSize={12} fill={theme.text.secondary}>{(v * extent).toFixed(0)}</text>
    </g>)}
    <path d={path(linear)} fill="none" stroke={theme.text.tertiary} strokeWidth={2} strokeDasharray="6 5" />
    <path d={path(stress)} fill="none" stroke={theme.accent.primary} strokeWidth={3} />
    <text x={306} y={405} textAnchor="middle" fontSize={13} fill={theme.text.primary}>Tensione longitudinale σx [MPa] · trazione positiva</text>
    <text transform="translate(20 194) rotate(-90)" textAnchor="middle" fontSize={13} fill={theme.text.primary}>Coordinata z nello spessore [mm]</text>
    <text x={76} y={20} fontSize={12} fill={theme.text.secondary}>z positivo verso la faccia superiore</text>
  </svg>;
}

export default function InitialResidualStressStudy() {
  const theme = useHostTheme();
  const [a2, setA2] = useCanvasState("residual-a2-v1", "-100");
  const [a3, setA3] = useCanvasState("residual-a3-v1", "0");
  const [a4, setA4] = useCanvasState("residual-a4-v1", "0");
  const [t, setT] = useCanvasState("residual-t-v1", "6");
  const [k, setK] = useCanvasState("residual-k-v1", "-0.2");
  const amplitudes = [a2, a3, a4].map(numberFromInput);
  const thickness = numberFromInput(t);
  const curvature = numberFromInput(k);
  const valid = amplitudes.every(v => Number.isFinite(v) && Math.abs(v) <= 100000)
    && Number.isFinite(thickness) && thickness > 0 && thickness <= 1000
    && Number.isFinite(curvature) && Math.abs(curvature) <= 1000;
  const stress = xi.map((_, i) => bases.reduce((s, b, j) => s + amplitudes[j] * b[i], 0));
  const linear = xi.map(x => x * amplitudes.reduce((s, a) => s + a, 0));
  const rms = Math.sqrt(integral(stress.map(v => v * v)) / 2);
  const forcePerWidth = integral(stress) * thickness / 2;
  const momentPerWidth = integral(stress.map((v, i) => v * xi[i])) * thickness * thickness / 4;
  const linearMoment = integral(linear.map((v, i) => v * xi[i])) * thickness * thickness / 4;
  const choose = (v2: number, v3: number, v4: number) => {
    setA2(String(v2)); setA3(String(v3)); setA4(String(v4));
  };
  return <Stack gap={20} style={{ maxWidth: 1180, margin: "0 auto", padding: 20 }}>
    <Stack gap={8}>
      <Text size="small" tone="secondary">LEVELER · STUDIO DELLO STATO INIZIALE · 23 SETTEMBRE 2026</Text>
      <H1>Lamiera libera: curvatura e tensioni residue sono due dati distinti</H1>
      <Text>Acciaio svolto a temperatura ambiente. Nel modello longitudinale a sezione uniforme, un profilo residuo può essere non nullo anche con forza e momento risultanti nulli.</Text>
    </Stack>

    <H2>Esplora un profilo autoequilibrato</H2>
    <Text tone="secondary">Curve ipotizzate per studiare il software: non sono misure, preset di laminazione o risultati della spianatrice. Le ampiezze sono contributi firmati alla tensione sulla faccia superiore.</Text>
    <Row wrap gap={8}>
      <Button onClick={() => choose(-100, 0, 0)}>P2 · superfici / nucleo</Button>
      <Button onClick={() => choose(0, -100, 0)}>P3 · doppia Z regolare</Button>
      <Button onClick={() => choose(0, 0, -100)}>P4 · più inversioni di segno</Button>
      <Button onClick={() => choose(-100, 0, 100)}>Superfici a zero, interno non nullo</Button>
    </Row>
    <Grid columns="repeat(auto-fit, minmax(270px, 1fr))" gap={24} align="start">
      <Stack gap={12}>
        <Grid columns={3} gap={12}>
          <Stack gap={4}><Text size="small">A2 [MPa]</Text><TextInput value={a2} onChange={setA2} /></Stack>
          <Stack gap={4}><Text size="small">A3 [MPa]</Text><TextInput value={a3} onChange={setA3} /></Stack>
          <Stack gap={4}><Text size="small">A4 [MPa]</Text><TextInput value={a4} onChange={setA4} /></Stack>
        </Grid>
        <Grid columns={2} gap={12}>
          <Stack gap={4}><Text size="small">Spessore t [mm]</Text><TextInput value={t} onChange={setT} /></Stack>
          <Stack gap={4}><Text size="small">Curvatura libera κ0 [1/m]</Text><TextInput value={k} onChange={setK} /></Stack>
        </Grid>
        <Text size="small" tone="secondary">Cambiare κ0 non cambia automaticamente σ0: i due ingressi descrivono insieme lo stato iniziale. La curva non ricostruisce la storia plastica.</Text>
        {valid ? <>
          <Grid columns={2} gap={12}>
            <Stat value={`${rms.toFixed(2)} MPa`} label="RMS iniziale del profilo" />
            <Stat value={`${curvature.toFixed(3)} 1/m`} label="Curvatura libera assegnata" />
          </Grid>
          <Table framed={false} headers={["Grandezza", "Valore"]} rows={[
            ["Tensione superiore / inferiore [MPa]", `${stress[50].toFixed(2)} / ${stress[0].toFixed(2)}`],
            ["Picco |σ0| [MPa]", Math.max(...stress.map(Math.abs)).toFixed(2)],
            ["Forza per unità di larghezza N/W [N/mm]", small(forcePerWidth)],
            ["Momento per unità di larghezza M/W [N]", small(momentPerWidth)],
            ["M/W del profilo lineare tratteggiato [N]", small(linearMoment)],
          ]} />
          <Text size="small" tone="secondary">RMS = √[∫σ0² dz / t]. Quadratura trapezoidale su 51 nodi; basi corrette per N = M = 0 e normalizzate sulla faccia superiore. Fonte: elaborazione analitica di questo studio.</Text>
          {Math.max(...stress.map(Math.abs)) > 300 && <Callout tone="warning">Il picco supera Sy = 300 MPa dell'esempio senza backstress iniziale. Questa combinazione richiede una verifica dello stato materiale prima di poter essere usata nel kernel; il dimostratore non tronca le tensioni.</Callout>}
        </> : <Callout tone="warning">Inserire valori numerici finiti: ampiezze entro ±100000 MPa, 0 &lt; t ≤ 1000 mm, |κ0| ≤ 1000 1/m. I limiti servono al dimostratore, non sono criteri fisici.</Callout>}
      </Stack>
      <Stack gap={8}>
        <Text weight="semibold">Tensione longitudinale iniziale lungo lo spessore</Text>
        {valid && <StressPlot stress={stress} linear={linear} thickness={thickness} />}
        <Text size="small"><span style={{ color: theme.accent.primary }}>Linea continua: profilo autoequilibrato.</span> <span style={{ color: theme.text.tertiary }}>Tratteggio: retta con lo stesso valore superiore, come il vecchio ingresso Sig_Long.</span></Text>
        <Text size="small" tone="secondary">Una retta non nulla porta momento: al rilascio elastico cambia la curvatura. Un profilo autoequilibrato sopravvive invece a un ciclo interamente elastico con rilascio finale.</Text>
      </Stack>
    </Grid>

    <Divider />
    <H2>Cosa sostiene la letteratura</H2>
    <Table headers={["Stato / fonte", "Evidenza utile", "Limite per Leveler"]} rows={[
      [<Link href="https://doi.org/10.2320/jinstmet1952.54.10_1120">Acciaio laminato a freddo · Yonetani 1990</Link>, "Anche compressione in superficie e al centro, con trazione intermedia.", "Non basta una parabola universale; dipende dal processo."],
      [<Link href="https://www.seaisi.org/storage/event_agendas/DEkk3QGGA90vmAvr1o7MpNSfUEBy3DkzlawdItmf.pdf">Acciaio da coil a caldo · Chang / CSC</Link>, "Slitting nello spessore: superfici compresse e andamento interno a N nel caso studiato.", "Orientamento da verificare; nessun default calibrato per la lamiera."],
      [<Link href="https://doi.org/10.1177/03093247241273805">Freddo + avvolgimento · Amado / Gurova 2025</Link>, "Nei due casi industriali l'avvolgimento non introduce plasticità aggiuntiva.", "La doppia Z non è inevitabile in ogni coil."],
      [<Link href="https://www2.lanl.gov/residual/docs/slit_yield_preprint.pdf">Profili autoequilibrati · Prime 2010</Link>, "Espansione di Legendre a partire dall'ordine 2 nella ricostruzione tramite slitting.", "Giustifica la base matematica; non assegna ampiezze al prodotto."],
    ]} />
    <Text tone="secondary" size="small">Ricerca consultata il 23/09/2026. Sono separati i profili nello spessore da quelli lungo la larghezza e le misure superficiali dalle ricostruzioni complete. I modi P2/P3/P4 sono una rappresentazione: non identificano da soli una causa metallurgica.</Text>

    <H2>Proposta per il software</H2>
    <Grid columns="repeat(auto-fit, minmax(270px, 1fr))" gap={24}>
      <Stack gap={8}>
        <Text weight="semibold">SheetSpecApp · ingresso comprensibile</Text>
        <Text>Curvatura libera misurata; profilo σ0(z) nullo, parametrico oppure importato; anteprima, RMS, forza e momento. Origine dichiarata: ipotesi, misura o simulazione della storia.</Text>
        <Text size="small" tone="secondary">“Caldo/freddo” descrive la provenienza. Non sceglie automaticamente un valore o una forma.</Text>
      </Stack>
      <Stack gap={8}>
        <Text weight="semibold">Kernel · stato e memoria coerenti</Text>
        <Text>Conservare σ0, κ0, backstress e incrudimento disponibili. Se la storia manca, dichiarare il riferimento al materiale fornito e l'ipotesi sulla memoria; σ0 e κ0 non la determinano.</Text>
        <Text size="small" tone="secondary">Non correggere silenziosamente un profilo misurato e non sommare gli RMS iniziale e finale. Lo scarico resta a forza e momento nulli.</Text>
      </Stack>
    </Grid>
    <Callout tone="neutral" title="Prima di usare il caso “rulli aperti” come validazione">
      Il kernel attuale impone κ = 0 nelle sezioni inattive. Ciò può ancora piegare una lamiera con coilset e, in alcuni casi, plastificarla. Va distinto un vero passaggio senza contatto dal ciclo di appiattimento elastico e rilascio. Questo studio non modifica il simulatore.
    </Callout>
  </Stack>;
}
