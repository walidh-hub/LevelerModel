function label = originLabel(app)
    provenance = app.asChar(app.field(app.Trace,'Provenance','manifest'));
    if strcmpi(provenance,'original')
        label = 'Traccia originale del run';
    elseif strcmpi(provenance,'original/live-summary')
        label = 'Riepilogo originale del punto; dettagli disponibili nel file';
    elseif strcmpi(provenance,'replay')
        label = 'Ricalcolo successivo al run';
    elseif strcmpi(provenance,'unrecorded/live-results')
        label = 'Risultati in memoria; iterazioni non registrate';
    else
        label = 'Solo manifest; dettaglio assente';
    end
end
