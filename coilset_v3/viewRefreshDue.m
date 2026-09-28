function [plotsDue, detailDue] = viewRefreshDue(force, plotsElapsed, detailElapsed, plotsCost, detailCost)
%VIEWREFRESHDUE Decide quali viste aggiornare con due orologi indipendenti.
% I tempi sono in secondi. elapsed=Inf indica una vista mai aggiornata.
% Mappe e Pareto si aggiornano piu' spesso dei dettagli del singolo punto.
% Il costo dell'ultimo frame riduce la frequenza, entro un'attesa massima:
% una creazione costosa non deve bloccare i risultati progressivi.

if ~(islogical(force) || isnumeric(force)) || ~isreal(force) || ...
        ~isscalar(force) || ~isfinite(force) || ~ismember(force,[0 1])
    error('Leveler:InvalidRefreshInput', 'force deve essere true oppure false.');
end
validateattributes(plotsElapsed, {'numeric'}, ...
    {'real','scalar','nonnegative','nonnan'}, mfilename, 'plotsElapsed');
validateattributes(detailElapsed, {'numeric'}, ...
    {'real','scalar','nonnegative','nonnan'}, mfilename, 'detailElapsed');
validateattributes(plotsCost, {'numeric'}, ...
    {'real','scalar','nonnegative','finite'}, mfilename, 'plotsCost');
validateattributes(detailCost, {'numeric'}, ...
    {'real','scalar','nonnegative','finite'}, mfilename, 'detailCost');

plotsInterval = min(1, max(0.15, 4*plotsCost));
detailInterval = min(2, max(0.75, 4*detailCost));
plotsDue = logical(force) || plotsElapsed >= plotsInterval;
detailDue = logical(force) || detailElapsed >= detailInterval;
end
