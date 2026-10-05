function [position,slope,curvature] = basisAt(x,mesh,pitch)
%BASISAT Basi che trasformano q in quota, pendenza e curvatura.
% x, mesh.X e pitch sono in mm; ogni riga corrisponde a un punto di x.
% position*q [mm], slope*q [adimensionale], curvature*q [1/mm].
% La curvatura lineare a tratti produce una deformata cubica C2.
    x = x(:);
    count = numel(mesh.X);
    position = zeros(numel(x),count+2);
    slope = position;
    curvature = position;
    for k = 1:numel(x)
        h = find(mesh.X<=x(k),1,'last');
        h = min(max(h,1),count-1);
        L = (mesh.X(h+1)-mesh.X(h))/pitch;
        s = (x(k)-mesh.X(h))/pitch;
        row = mesh.Position(h,:)+s*mesh.Slope(h,:);
        row(h:h+1) = row(h:h+1)+[s^2/2-s^3/(6*L),s^3/(6*L)];
        derivative = mesh.Slope(h,:);
        derivative(h:h+1) = derivative(h:h+1)+[s-s^2/(2*L),s^2/(2*L)];
        position(k,:) = [1,(x(k)-mesh.X(1))/pitch,row];
        slope(k,:) = [0,1,derivative]/pitch;
        curvature(k,h+2:h+3) = [1-s/L,s/L]/pitch^2;
    end
end
