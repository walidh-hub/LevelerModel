function order = spreadOrder(n)
% Visita prima gli estremi e poi i punti intermedi, per distribuire un
% budget limitato lungo tutta la frontiera senza favorire il primo obiettivo.
if n <= 2, order = 1:n; return; end
order = [1 n];
intervals = [1 n];
while ~isempty(intervals)
    range = intervals(1, :);
    intervals(1, :) = [];
    middle = floor(mean(range));
    if middle > range(1) && middle < range(2)
        order(end + 1) = middle; %#ok<AGROW>
        intervals(end + 1, :) = [range(1) middle]; %#ok<AGROW>
        intervals(end + 1, :) = [middle range(2)]; %#ok<AGROW>
    end
end
end
