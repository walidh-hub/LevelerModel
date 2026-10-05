function textIndex = arrayIndex(~, value, linearIndex)
    if isvector(value)
        textIndex = sprintf('[%d]', linearIndex);
        return;
    end
    dims = size(value);
    subscripts = cell(1, numel(dims));
    [subscripts{:}] = ind2sub(dims, linearIndex);
    pieces = cellfun(@num2str, subscripts, 'UniformOutput', false);
    textIndex = ['[' strjoin(pieces, ',') ']'];
end
