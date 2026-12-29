function waveForceLog(kind, position, wave, drop, mix, terms)
%WAVEFORCELOG Append one line about the wave momentum equation of one node.
%
%   WAVEFORCELOG(KIND, POSITION, WAVE, DROP, MIX) appends the wave velocity,
%   flow and frequency and the base film velocity of the node to the file
%   named by the application data waveForceLogFile. POSITION is
%   [time step, node, point iteration]. With KIND 'force' and TERMS =
%   [Uwups Uwiter Uwold thick Fwtot DZ DT RHOF] of the momentum equation, the
%   line holds also these terms, each part of the force computed again, the
%   total computed again, and the new velocity before and after it is bounded.

z = position(2);
base = wave.film.base;
names = ["U" "W" "FREQUENCY" "baseU"];
values = {wave.U(z, 1), wave.W(z, 1), wave.FREQUENCY(z, 1), base.U(z, 1)};
if strcmp(kind, 'force')
    Uwups = terms(1);
    Uwiter = terms(2);
    Uwold = terms(3);
    thick = terms(4);
    Fwtot = terms(5);
    DZ = terms(6);
    DT = terms(7);
    RHOF = terms(8);
    unbounded = (Uwups*Uwiter + Uwold*DZ/DT + Fwtot*DZ/(RHOF*thick)) ...
        / (Uwiter + DZ/DT);
    vaporU = mix.vapor.U(z);
    names = [names "Uwups" "Uwiter" "Uwold" "thick" "Fwtot" "DZ" "DT" "RHOF" ...
        "FVAPOR" "FDRAG" "FSHEAR" "FBUOY" "FGRAV" "FDEP" "FBASE" "FBASEMASS" ...
        "FTOTagain" "THICK" "BETA" "vaporU" "liquidU" "AFFNC" "Unew" "Ubounded"];
    values = [values {Uwups, Uwiter, Uwold, thick, Fwtot, DZ, DT, RHOF, ...
        wave.FVAPOR(z), wave.FDRAG(z), wave.FSHEAR(z), wave.FBUOY(z), ...
        wave.FGRAV(z), wave.FDEP(drop, z), wave.FBASE(drop, z), ...
        wave.FBASEMASS(drop, z), wave.FTOT(drop, z), wave.THICK(z), ...
        wave.BETA(z), vaporU, mix.liquid.U(z), mix.AFFNC(z), unbounded, ...
        min(max(unbounded, 0), vaporU)}];
end

fid = fopen(getappdata(0, 'waveForceLogFile'), 'a');
closeFile = onCleanup(@() fclose(fid));
fprintf(fid, '%s step=%d node=%d iteration=%d', ...
    kind, position(1), position(2), position(3));
for k = 1:numel(values)
    fprintf(fid, ' %s=%s', names(k), numberText(values{k}));
end
fprintf(fid, '\n');

end

function text = numberText(value)
% The first element with every digit; a complex number with both parts.
value = value(1);
if isreal(value)
    text = sprintf('%.17g', value);
else
    text = sprintf('%.17g%+.17gi', real(value), imag(value));
end
end
