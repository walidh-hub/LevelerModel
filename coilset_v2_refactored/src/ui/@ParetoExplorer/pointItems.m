function [items, indices] = pointItems(app, indices)
    % La voce zero non e' mai un campione: evita selezioni fittizie
    % prima della prima valutazione o dopo l'invalidazione dei dati.
    items = cell(1, numel(indices));
    for k = 1:numel(indices)
        point = app.Result.Points(indices(k), :);
        items{k} = sprintf('n. %d | IN %.6g, OUT %.6g mm', ...
            indices(k), point(1), point(2));
    end
    if isempty(indices)
        if isempty(app.Result.Points)
            items = {'In attesa dati'};
        else
            items = {'Nessun punto ammissibile'};
        end
        indices = 0;
    else
        items = [{'Nessun campione selezionato'}, items];
        indices = [0; indices(:)];
    end
end
