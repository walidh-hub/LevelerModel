function keep = paretoMask(objectives, feasible)
%PARETOMASK Punti non dominati quando tutti gli obiettivi vanno minimizzati.
% Una riga domina un'altra se non peggiora alcun obiettivo e ne migliora
% almeno uno. Valori identici restano entrambi: possono avere intermesh
% diversi. I punti non ammissibili o non finiti non appartengono alla frontiera.

if ~isnumeric(objectives) || ~isreal(objectives) || ~ismatrix(objectives)
    error('Leveler:InvalidObjectives', 'Gli obiettivi devono essere una matrice reale.');
end
if nargin < 2
    feasible = true(size(objectives, 1), 1);
end
if numel(feasible) ~= size(objectives, 1)
    error('Leveler:InvalidFeasibility', 'Occorre un valore di ammissibilita per ogni punto.');
end
keep = logical(feasible(:)) & all(isfinite(objectives), 2);
indices = find(keep);
for k = indices'
    others = objectives(indices, :);
    dominates = all(others <= objectives(k, :), 2) & ...
        any(others < objectives(k, :), 2);
    if any(dominates)
        keep(k) = false;
    end
end
end
