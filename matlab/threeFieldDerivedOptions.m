function options = threeFieldDerivedOptions()
%THREEFIELDDERIVEDOPTIONS The options of exportDerived for the three-field
%solver, as a cell row of name-value arguments.
%
%   OPTIONS = THREEFIELDDERIVEDOPTIONS(); exportDerived(solver, OPTIONS{:})
%
%   - partners, partnerNames: film and drop methods that take the other field
%     get the recorded drop or film of the same state.
%   - copyClasses: every call works on copies, because the velocity searches
%     leave their iterate in the field.
%   - flags: 'enhanced' of Drop.MDEP and 'opt' of Drop.FTOT and Drop.UEQUIL,
%     both values.
%   - perNodeMethods: the iterative methods, also called node by node, which is
%     how the solver calls them.

options = { ...
    'partners', ["filmInit" "dropInit"; "film" "drop"], ...
    'partnerNames', ["film" "drop"], ...
    'copyClasses', ["Solvers.AbstractFilm" "Solvers.ThreeField.Drop"], ...
    'flags', struct('enhanced', [false true], 'opt', [0 1]), ...
    'perNodeMethods', ["MENT" "UEQUILS" "UEQUIL" "MDEP"]};

end
