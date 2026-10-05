%GENERATEMACHINEGEOMETRYPAPER Figura autonoma della geometria della spianatrice.
% Eseguire questo script da MATLAB. Produce soltanto la figura della macchina,
% in PNG a 1200 dpi, SVG e PDF vettoriali, in figures/output.
% Modificare i valori qui sotto per riprodurre una specifica configurazione.
% Tutte le lunghezze sono in mm; K0 e' la curvatura libera iniziale in 1/mm.

N = 5;                 % Numero totale di rulli, dispari; il primo e' inferiore.
P = 90;                % Passo orizzontale fra rulli consecutivi.
R = 50;                % Raggio fisico di ciascun rullo; diametro D = 2*R.
t = 6;                 % Spessore della lamiera.
I_in = 4;              % Luce verticale fra le superfici dei primi due rulli.
I_out = 2;             % Luce verticale fra le superfici degli ultimi due.
K0 = -0.2e-3;          % Curvatura libera iniziale della lamiera.

if N < 5 || mod(N, 2) ~= 1
    error('PaperFigure:InvalidRollCount', ...
        'Servono almeno cinque rulli e un numero totale dispari.');
end

figureDir = fileparts(mfilename('fullpath'));
projectDir = fileparts(figureDir);
outputDir = fullfile(figureDir, 'output');
if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end
addpath(projectDir);
setupCoilset();

% Il kernel usa lo spostamento del banco superiore, che non coincide con la
% luce fra le superfici: per ogni rullo superiore luce = t - spostamento.
% Interpoliamo gli spostamenti affinche' il secondo e il penultimo rullo
% superiore abbiano esattamente le luci richieste qui sopra.
firstFraction = 1/(N-1);
lastFraction = (N-2)/(N-1);
firstShift = t-I_in;
lastShift = t-I_out;
shiftSpan = (lastShift-firstShift)/(lastFraction-firstFraction);
kernelIn = firstShift-firstFraction*shiftSpan;
kernelOut = kernelIn+shiftSpan;

sheet = normalizeSheet();
sheet.Geo.t = t;
sheet.Defects.K0_Geo = K0;
machine = struct('N', N, 'P', P, 'R', R, ...
    'I_in', kernelIn, 'I_out', kernelOut);
p = sheetToParameters(sheet, machine);
geometry = solveRollerContact(p, p.K0);
if ~geometry.Converged
    error('PaperFigure:ContactNotConverged', ...
        'Il contatto non converge per i parametri selezionati.');
end

pageWidthCm = 18;
fig = figure('Color', 'w', 'Units', 'centimeters', ...
    'Position', [2 2 pageWidthCm 8], 'Visible', 'on');
ax = axes(fig, 'Position', [0.025 0.06 0.95 0.87]);
hold(ax, 'on');
axis(ax, 'equal');
axis(ax, 'off');

xRoll = geometry.Machine_X;
yRoll = geometry.Machine_Y;
xEnd = xRoll(end);
dimensionColor = [0.12 0.12 0.12];

% Lamiera: bordo superiore/inferiore dello spessore e asse medio blu.
xSheet = geometry.X(:);
ySheet = geometry.Y(:);
fill(ax, [xSheet; flipud(xSheet)], ...
    [ySheet-t/2; flipud(ySheet+t/2)], [0.84 0.91 1], ...
    'EdgeColor', 'none');
plot(ax, xSheet, ySheet-t/2, 'Color', [0.04 0.27 0.76], 'LineWidth', 0.7);
plot(ax, xSheet, ySheet+t/2, 'Color', [0.04 0.27 0.76], 'LineWidth', 0.7);
plot(ax, xSheet, ySheet, 'Color', [0.04 0.27 0.76], 'LineWidth', 1.2);

theta = linspace(0, 2*pi, 241);
for j = 1:N
    fill(ax, xRoll(j)+R*cos(theta), yRoll(j)+R*sin(theta), ...
        [0.88 0.89 0.90], 'EdgeColor', [0.14 0.14 0.14], ...
        'LineWidth', 0.8);
end

% I punti rossi identificano i contatti. Nessun valore angolare e' scritto.
active = geometry.Active;
plot(ax, geometry.Contact_X(active), geometry.Contact_Y(active), '.', ...
    'Color', [0.78 0.08 0.08], 'MarkerSize', 11);

% Diametro D disegnato all'interno del rullo centrale.
centerIndex = (N+1)/2;
diameterX = xRoll(centerIndex);
rollTop = yRoll(centerIndex) + R;
rollBottom = yRoll(centerIndex) - R;
drawDimension(ax, [diameterX rollBottom], [diameterX rollTop], dimensionColor, 5);
text(ax, diameterX, yRoll(centerIndex), 'D', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'BackgroundColor', [0.88 0.89 0.90], 'Margin', 2, ...
    'FontSize', 18, 'Color', dimensionColor);

% Passo P fra i centri di due rulli consecutivi.
pitchY = max(yRoll+R) + 30;
plot(ax, [xRoll(1) xRoll(1)], [3 pitchY+5], ...
    'Color', dimensionColor, 'LineWidth', 0.65);
plot(ax, [xRoll(2) xRoll(2)], [yRoll(2)+R+3 pitchY+5], ...
    'Color', dimensionColor, 'LineWidth', 0.65);
drawDimension(ax, [xRoll(1) pitchY], [xRoll(2) pitchY], dimensionColor, 5);
text(ax, P/2, pitchY+14, 'P', ...
    'HorizontalAlignment', 'center', 'FontSize', 18, 'Color', dimensionColor);

% Le luci I_in e I_out sono fra il top del rullo inferiore e il bottom
% dell'adiacente rullo superiore. Non sono spostamenti del banco.
entryLowerTop = yRoll(1)+R;
entryUpperBottom = yRoll(2)-R;
exitUpperBottom = yRoll(N-1)-R;
exitLowerTop = yRoll(N)+R;
if abs((entryUpperBottom-entryLowerTop)-I_in) > 1e-9 || ...
        abs((exitUpperBottom-exitLowerTop)-I_out) > 1e-9
    error('PaperFigure:InconsistentGap', ...
        'Le luci dei rulli non corrispondono alle quote richieste.');
end
inArrowX = -R-31;
outArrowX = xEnd+R+31;
drawGap(ax, inArrowX, xRoll(1), entryLowerTop, ...
    xRoll(2), entryUpperBottom, dimensionColor);
drawGap(ax, outArrowX, xRoll(N), exitLowerTop, ...
    xRoll(N-1), exitUpperBottom, dimensionColor);
text(ax, inArrowX-9, entryUpperBottom+33, 'I_{in}', ...
    'HorizontalAlignment', 'right', 'FontSize', 32, ...
    'Color', dimensionColor, 'Interpreter', 'tex');
text(ax, outArrowX+9, exitUpperBottom+33, 'I_{out}', ...
    'HorizontalAlignment', 'left', 'FontSize', 32, ...
    'Color', dimensionColor, 'Interpreter', 'tex');

xlim(ax, [-R-145 xEnd+R+145]);
ylim(ax, [-2*R-t/2-30 pitchY+37]);

pngFile = fullfile(outputDir, 'machine_geometry_paper.png');
svgFile = fullfile(outputDir, 'machine_geometry_paper.svg');
pdfFile = fullfile(outputDir, 'machine_geometry_paper.pdf');
% print conserva l'intera pagina impostata, evitando il ritaglio automatico
% di exportgraphics attorno agli oggetti piu' esterni.
set(fig, 'PaperUnits', 'centimeters', 'PaperPositionMode', 'manual', ...
    'PaperPosition', [0 0 pageWidthCm 8], 'PaperSize', [pageWidthCm 8]);
print(fig, pngFile, '-dpng', '-r1200');
print(fig, svgFile, '-dsvg', '-painters');
print(fig, pdfFile, '-dpdf', '-painters');
fprintf('PNG: %s\nSVG: %s\nPDF: %s\n', pngFile, svgFile, pdfFile);

function drawGap(ax, xArrow, xLower, lowerTop, xUpper, upperBottom, color)
    guideDirection = sign(xLower-xArrow);
    guideEnd = xArrow+guideDirection*3;
    plot(ax, [xLower guideEnd], [lowerTop lowerTop], ':', ...
        'Color', color, 'LineWidth', 0.65);
    plot(ax, [xUpper guideEnd], [upperBottom upperBottom], ':', ...
        'Color', color, 'LineWidth', 0.65);
    if lowerTop == upperBottom
        return;
    end
    drawDimension(ax, [xArrow lowerTop], [xArrow upperBottom], color, 4);
end

function drawDimension(ax, pointA, pointB, color, headLength)
    direction = pointB-pointA;
    length = hypot(direction(1), direction(2));
    if length <= eps
        error('PaperFigure:ZeroDimension', 'Una quota non puo'' avere lunghezza zero.');
    end
    unit = direction/length;
    normal = [-unit(2) unit(1)];
    headHalfWidth = 1.7;
    outside = length < 3*headLength;
    if outside
        % Frecce esterne per quote di pochi millimetri; punte sulle quote.
        lineStart = pointA-(headLength+3)*unit;
        lineEnd = pointB+(headLength+3)*unit;
        baseA = pointA-headLength*unit;
        baseB = pointB+headLength*unit;
    else
        lineStart = pointA;
        lineEnd = pointB;
        baseA = pointA+headLength*unit;
        baseB = pointB-headLength*unit;
    end
    plot(ax, [lineStart(1) lineEnd(1)], [lineStart(2) lineEnd(2)], ...
        'Color', color, 'LineWidth', 0.8);
    arrowHead(ax, pointA, baseA, normal, headHalfWidth, color);
    arrowHead(ax, pointB, baseB, normal, headHalfWidth, color);
end

function arrowHead(ax, tip, base, normal, halfWidth, color)
    patch(ax, [tip(1) base(1)+halfWidth*normal(1) ...
        base(1)-halfWidth*normal(1)], ...
        [tip(2) base(2)+halfWidth*normal(2) ...
        base(2)-halfWidth*normal(2)], color, ...
        'EdgeColor', color, 'LineWidth', 0.3);
end
