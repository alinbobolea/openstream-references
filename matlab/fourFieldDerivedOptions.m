function options = fourFieldDerivedOptions()
%FOURFIELDDERIVEDOPTIONS The options of exportDerived for the four-field
%solver, as a cell row of name-value arguments.
%
%   OPTIONS = FOURFIELDDERIVEDOPTIONS(); exportDerived(solver, OPTIONS{:})
%
%   The options of threeFieldDerivedOptions, which hold for the four-field
%   classes too (they are film and drop classes), and childrenOfFields: the
%   base film and the wave are called with the drop of the same state, each on
%   a fresh copy of its film.

options = [threeFieldDerivedOptions(), {'childrenOfFields', true}];

end
