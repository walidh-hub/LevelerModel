function mesh = integrationMesh(nodes,pitch)
%INTEGRATIONMESH Integra le basi di curvatura lineare a tratti.
% nodes e pitch sono in mm. Position, Slope e Mass sono matrici rispetto
% alle coordinate scalate q = [y0; P*theta0; P^2*kappa_nodale].
% La stessa discretizzazione serve a energia, contatto e ricostruzione.
    count = numel(nodes);
    position = zeros(count);
    slope = zeros(count);
    mass = zeros(count);
    for h = 1:count-1
        L = (nodes(h+1)-nodes(h))/pitch;
        slope(h+1,:) = slope(h,:);
        slope(h+1,h:h+1) = slope(h+1,h:h+1)+L/2;
        position(h+1,:) = position(h,:)+L*slope(h,:);
        position(h+1,h:h+1) = position(h+1,h:h+1)+L^2*[1/3,1/6];
        mass(h:h+1,h:h+1) = mass(h:h+1,h:h+1)+L/6*[2,1;1,2];
    end
    mesh = struct('X',nodes,'Position',position,'Slope',slope,'Mass',mass);
end
