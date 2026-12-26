classdef FakeParentField < matlab.mixin.Copyable
    %FAKEPARENTFIELD Stands for the composite film of the four-field solver: it
    % holds a child (base) that holds it back (film), and a deep copy makes a
    % copy of the child and points it at the new parent, as upstream's
    % Film.copyElement does.
    %
    % NZ = 3 nodes; the child's U = OFFSET + node index.

    properties
        NZ = 3
        base
    end

    methods

        function parent = FakeParentField(offset)
            if nargin > 0
                parent.base = TestData.FakeChildField(offset);
                parent.base.film = parent;
            end
        end

    end

    methods (Access = protected)

        function cp = copyElement(parent)
            cp = copyElement@matlab.mixin.Copyable(parent);
            cp.base = copy(cp.base);
            cp.base.film = cp;
        end

    end

end
