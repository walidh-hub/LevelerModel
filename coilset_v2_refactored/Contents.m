% COILSET V2 REFACTORED — spianatura longitudinale, due obiettivi.
%
% Avvio
%   startCoilset  - Configura la distribuzione e apre LevelerSuite.
%   setupCoilset  - Configura i moduli senza aprire finestre.
%   coilsetRoot   - Restituisce la radice per risorse e output.
%
% Moduli (vedere README.md e docs/MAINTENANCE.md)
%   src/ui            - Suite, app, editor, Pareto e visualizzatore log.
%   src/sheet         - Validazione lamiera e conversione degli input.
%   src/physics       - Contatto, materiale, scarico e metriche.
%   src/optimization  - Griglia, gradiente e frontiera Pareto.
%   src/logging       - Registrazione di esiti e tracce.
%
% Le cartelle @Classe contengono i metodi della medesima classe MATLAB.
% I package +rollcontact e +intermesh raccolgono gli helper numerici.
% setupCoilset aggiunge solo le cartelle padre; evitare genpath.
