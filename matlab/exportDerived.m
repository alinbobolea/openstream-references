function derived = exportDerived(solver, opts)
%EXPORTDERIVED Value of every public derived-output method, per stored state.
%
%   DERIVED = EXPORTDERIVED(SOLVER) calls, for every stored state of a solved
%   solver, every public method that returns a value, without a node index,
%   and returns the values as plain data.
%
%   Roots. Every public property of SOLVER that holds a non-empty array of
%   objects of one of the classes in opts.objectClasses is a root (for the
%   mixture solver: mixtureInit, the iteration states of the steady run, and
%   mixture, the physical time steps). Each element of a root is a stored
%   state. Within a state, every public property that holds an object of one
%   of those classes is a child (for a mixture: liquid and vapor); the child's
%   methods are called too. Children of children are not followed.
%
%   Methods. A method is called when it is public (hidden ones included), is
%   not static, is defined in a class whose name starts with one of
%   opts.includePrefixes and is not in opts.excludedClasses, is not a
%   constructor or a property accessor, and declares at least one output. It
%   is called with all its declared outputs. The inputs after the object are
%   given as follows, in the order the method declares them; trailing inputs
%   named zIdx or skipAdjustments are left out (the method then uses all
%   nodes); twall is the first output of the state's own TWALL (for a child,
%   its parent's); UPold and MCTold are the values of UP and MCT of the
%   previous stored state of the same root. A method with any other input
%   (for example AFDISTR: param1, param2) is not called and is listed.
%
%   Result.
%
%   - derived.methods: one element per class and method found: class, name,
%     inputNames (the names after the object), outputNames, exported
%     (logical) and reason (why not, or '').
%   - derived.<root>: a struct array, one element per stored state, with
%       values        a struct with one field per exported method: its value,
%                     or, for a method with several outputs, a struct with
%                     one field per declared output;
%       errorId       a struct with the same fields: '' when the call
%                     succeeded, else the MATLAB error identifier, or
%                     References:NoPreviousState (UPold or MCTold needed in the
%                     first state of a root) or References:NoWallTemperature;
%       errorMessage  the same, with the messages;
%       nodeByNode    the same, logical: true when the call for all nodes
%                     errored and the value is built from one call per node;
%       children      a struct with one field per child property, holding the
%                     same four structs (values, errorId, errorMessage,
%                     nodeByNode) for the child.
%     A value of a failed call is [].
%
%   A method whose call for all nodes errors is called once per node (the node
%   index and, for every numeric input with one row per node, that node's row
%   are given); its outputs are stacked, which needs numeric or logical
%   outputs. If that fails too, the failure of the call for all nodes is
%   recorded. No error of a method stops the export. Warnings are switched
%   off during the export and restored after it. The summary is printed.
%
%   Partners. A method of one phase or field that takes the other one (inputs
%   named in opts.partnerNames, by default liquid or vapor; film or drop for
%   the three-field solver) is called when opts.partners pairs the root of the
%   state with the root of the other: a two-column string array, each row two
%   root names whose elements of the same index belong together (in both
%   directions), for example ["liquidInit" "vaporInit"; "liquid" "vapor"].
%   The element of the partner root with the same index is given as the input.
%   Without partners (the default) such a method is not called and is listed.
%
%   Fresh copies. opts.copyClasses names classes (with their subclasses) whose
%   objects are copied before every call, the object of the method and every
%   object given to it, so that a method that leaves an iterate in an object
%   (upstream's film and drop velocity searches do) changes neither the
%   solver's states nor the next call. The copy is MATLAB's copy(), so these
%   classes must be matlab.mixin.Copyable.
%
%   Flags. opts.flags is a struct whose field names are inputs that stand after
%   the node index, each with the values to use, for example
%   struct('enhanced', [false true], 'opt', [0 1]). Such a trailing input is
%   left out of the call without a node index, as zIdx is, and a method whose
%   last two inputs are zIdx and a flag is also called once for each value
%   (all nodes given). Each state then has
%       variants      values, errorId, errorMessage and nodeByNode as above,
%                     with fields <method>_<flag>_<value>, e.g.
%                     MDEP_enhanced_0.
%
%   Per node. The methods named in opts.perNodeMethods are also called once
%   for each node with that node index alone: an iterative method stops on the
%   nodes it is asked for, so its value for one node is not the value in the
%   call for all of them. A method with a flag is called so for each value of
%   the flag, any other for its own call. Each state then has
%       perNode       values, errorId and errorMessage, with fields <method>
%                     or <method>_<flag>_<value>, the values stacked over the
%                     nodes.
%
%   Without flags and perNodeMethods (the default) the states have no
%   variants and no perNode.
%
%   Children of fields. With opts.childrenOfFields true, a child is given the
%   partner of its state (the base film and the wave of a four-field film take
%   the drop), and when the class of the state is one of opts.copyClasses the
%   child is called on a fresh copy of its parent, not on a copy of itself: a
%   child that reads its parent (the base film reads the composite film, which
%   reads the base film) then sees what the call changed in it. Without the
%   option (the default) a child gets no partner and is copied on its own.
%
%   Name-value options: includePrefixes (default "Solvers."), excludedClasses
%   (default "Solvers.AbstractField"), objectClasses (default
%   ["Solvers.AbstractField" "Solvers.AbstractPhase"]), partners (default
%   none), partnerNames (default ["liquid" "vapor"]), copyClasses (default
%   none), flags (default none), perNodeMethods (default none),
%   childrenOfFields (default false). The first three are for the tests of
%   this function.

arguments
    solver (1,1)
    opts.includePrefixes (1,:) string = "Solvers."
    opts.excludedClasses (1,:) string = "Solvers.AbstractField"
    opts.objectClasses (1,:) string = ["Solvers.AbstractField" "Solvers.AbstractPhase"]
    opts.partners (:,2) string = strings(0, 2)
    opts.partnerNames (1,:) string = ["liquid" "vapor"]
    opts.copyClasses (1,:) string = strings(1, 0)
    opts.flags (1,1) struct = struct()
    opts.perNodeMethods (1,:) string = strings(1, 0)
    opts.childrenOfFields (1,1) logical = false
end

warningState = warning('off', 'all');
restoreWarnings = onCleanup(@() warning(warningState));

partnerInputs = strings(1, 0);
if ~isempty(opts.partners)
    partnerInputs = opts.partnerNames;
end
flagNames = reshape(string(fieldnames(opts.flags)), 1, []);
config = struct('includePrefixes', opts.includePrefixes, ...
    'excludedClasses', opts.excludedClasses, 'objectClasses', opts.objectClasses, ...
    'partnerInputs', partnerInputs, 'copyClasses', opts.copyClasses, ...
    'flags', opts.flags, 'omitted', ["zIdx" "skipAdjustments" flagNames], ...
    'perNodeMethods', opts.perNodeMethods, 'parent', [], 'childName', "");

derived = struct();
derived.methods = struct('class', {}, 'name', {}, 'inputNames', {}, ...
    'outputNames', {}, 'exported', {}, 'reason', {});
seenClasses = strings(1, 0);

for rootName = rootNames(solver, config)
    objects = solver.(rootName);
    states = cell(1, numel(objects));
    previous = [];
    for k = 1:numel(objects)
        obj = objects(k);
        partner = partnerOf(solver, rootName, k, opts.partners);
        [state, methods, twall] = oneObject(obj, previous, [], config, partner);
        [seenClasses, derived.methods] = addMethods(seenClasses, derived.methods, ...
            class(obj), methods);

        children = struct();
        for childName = childNames(obj, config)
            child = obj.(childName);
            previousChild = [];
            if ~isempty(previous) && isfield(previous.children, childName)
                previousChild = previous.children.(childName);
            end
            context = struct('twall', {twall}, 'nz', numberOfNodes(obj, NaN));
            childConfig = config;
            childPartner = [];
            if opts.childrenOfFields
                childConfig.parent = obj;
                childConfig.childName = childName;
                childPartner = partner;
            end
            [childState, childMethods] = oneObject(child, previousChild, context, ...
                childConfig, childPartner);
            [seenClasses, derived.methods] = addMethods(seenClasses, derived.methods, ...
                class(child), childMethods);
            children.(childName) = childState;
        end
        state.children = children;
        states{k} = state;
        previous = state;
    end
    derived.(rootName) = [states{:}];
end

printSummary(derived);

end

function partner = partnerOf(solver, rootName, index, partners)
% The element of the partner root with the same index, or [] when the root has
% no partner (or the partner has fewer elements).
partner = [];
for row = 1:size(partners, 1)
    for side = 1:2
        if partners(row, side) == rootName
            other = readProperty(solver, partners(row, 3 - side));
            if ~isempty(other) && isobject(other) && numel(other) >= index
                partner = other(index);
                return
            end
        end
    end
end
end

function names = rootNames(solver, config)
% Public properties of the solver that hold a non-empty array of objects of
% an object class.
names = strings(1, 0);
for p = reshape(string(properties(solver)), 1, [])
    value = readProperty(solver, p);
    if ~isempty(value) && isobject(value) && isOfClass(value, config.objectClasses)
        names(end+1) = p; %#ok<AGROW>
    end
end
end

function names = childNames(obj, config)
% Public, stored properties of a state that hold one object of an object class.
names = strings(1, 0);
mc = metaclass(obj);
for k = 1:numel(mc.PropertyList)
    property = mc.PropertyList(k);
    if property.Dependent || ~(ischar(property.GetAccess) && strcmp(property.GetAccess, 'public'))
        continue
    end
    value = readProperty(obj, property.Name);
    if isscalar(value) && isobject(value) && isOfClass(value, config.objectClasses)
        names(end+1) = string(property.Name); %#ok<AGROW>
    end
end
end

function value = readProperty(obj, name)
% A property value, or [] when it cannot be read.
try
    value = obj.(name);
catch
    value = [];
end
end

function tf = isOfClass(value, classNames)
tf = false;
for name = classNames
    if isa(value, char(name))
        tf = true;
        return
    end
end
end

function n = numberOfNodes(obj, fallback)
% The number of axial nodes of a state (NaN when it cannot be read).
n = fallback;
try
    n = double(obj.NZ);
catch
end
end

function [state, methods, twall] = oneObject(obj, previous, context, config, partner)
% The four structs of one object, the list of its methods, and its TWALL.
% PREVIOUS is the state struct of the previous stored state, or []; PARTNER is the
% other phase of the same stored state, or [] (the default).
if nargin < 5
    partner = [];
end
methods = describeMethods(obj, config);
if isempty(context)
    context = struct('twall', {[]}, 'nz', numberOfNodes(obj, NaN));
else
    context.nz = numberOfNodes(obj, context.nz);
end

values = struct();
errorId = struct();
errorMessage = struct();
nodeByNode = struct();

% TWALL first: other methods take its first output.
order = 1:numel(methods);
isTwall = strcmp({methods.name}, 'TWALL') & [methods.exported];
order = [order(isTwall) order(~isTwall)];

variants = struct('values', struct(), 'errorId', struct(), ...
    'errorMessage', struct(), 'nodeByNode', struct());
perNode = struct('values', struct(), 'errorId', struct(), 'errorMessage', struct());

twall = context.twall;
for index = order
    method = methods(index);
    if ~method.exported
        continue
    end
    name = method.name;
    [args, givenId, givenMessage] = givenInputs(method, previous, twall, ...
        partner, config);
    [value, id, message, byNode] = deal([], givenId, givenMessage, false);
    if isempty(givenId)
        [value, id, message, byNode] = evaluate(obj, method, args, {}, {}, ...
            context.nz, config);
    end
    values.(name) = value;
    errorId.(name) = id;
    errorMessage.(name) = message;
    nodeByNode.(name) = byNode;
    if strcmp(name, 'TWALL') && isempty(id)
        twall = firstOutput(value);
    end

    % The calls with a flag, and the calls node by node; inputs that cannot
    % be given are recorded for them too.
    flag = flagOf(method, config);
    tails = {{}};
    labels = {name};
    if strlength(flag) > 0
        settings = reshape(config.flags.(char(flag)), 1, []);
        tails = arrayfun(@(s) {s}, settings, 'UniformOutput', false);
        labels = arrayfun(@(s) sprintf('%s_%s_%d', name, char(flag), s), ...
            double(settings), 'UniformOutput', false);
    end
    for t = 1:numel(tails)
        label = labels{t};
        if strlength(flag) > 0
            [v, i, m, b] = deal([], givenId, givenMessage, false);
            if isempty(givenId) && isfinite(context.nz)
                [v, i, m, b] = evaluate(obj, method, args, ...
                    {(1:context.nz).'}, tails{t}, context.nz, config);
            end
            variants.values.(label) = v;
            variants.errorId.(label) = i;
            variants.errorMessage.(label) = m;
            variants.nodeByNode.(label) = b;
        end
        if any(strcmp(name, config.perNodeMethods)) && hasInput(method, 'zIdx')
            [v, i, m] = deal([], givenId, givenMessage);
            if isempty(givenId) && isfinite(context.nz)
                [v, i, m] = evaluatePerNode(obj, method, args, tails{t}, ...
                    context.nz, config);
            end
            perNode.values.(label) = v;
            perNode.errorId.(label) = i;
            perNode.errorMessage.(label) = m;
        end
    end
end

state = struct('values', values, 'errorId', errorId, ...
    'errorMessage', errorMessage, 'nodeByNode', nodeByNode);
if ~isempty(fieldnames(config.flags))
    state.variants = variants;
end
if ~isempty(config.perNodeMethods)
    state.perNode = perNode;
end
end

function value = firstOutput(value)
% The first output of a recorded multi-output value.
if isstruct(value)
    names = fieldnames(value);
    value = value.(names{1});
end
end

function list = describeMethods(obj, config)
% The methods of OBJ that the export considers, with the verdict on each.
mc = metaclass(obj);
shortName = regexprep(mc.Name, '^.*\.', '');
list = struct('class', {}, 'name', {}, 'inputNames', {}, 'outputNames', {}, ...
    'exported', {}, 'reason', {});
provided = ["twall" "UPold" "MCTold" config.partnerInputs];
omitted = config.omitted;

for k = 1:numel(mc.MethodList)
    method = mc.MethodList(k);
    definingClass = method.DefiningClass.Name;
    if ~(ischar(method.Access) && strcmp(method.Access, 'public')) ...
            || method.Static || method.Abstract ...
            || strcmp(method.Name, shortName) || contains(method.Name, '.') ...
            || ~any(startsWith(definingClass, config.includePrefixes)) ...
            || any(strcmp(definingClass, config.excludedClasses))
        continue
    end
    inputNames = reshape(string(method.InputNames), 1, []);
    inputNames = inputNames(2:end);
    outputNames = reshape(string(method.OutputNames), 1, []);

    reason = '';
    if isempty(outputNames)
        reason = 'the method declares no output';
    else
        while ~isempty(inputNames) && any(inputNames(end) == omitted)
            inputNames(end) = [];
        end
        needed = setdiff(inputNames, provided, 'stable');
        if ~isempty(needed)
            reason = sprintf('the method needs the input %s', strjoin(needed, ', '));
        end
    end
    allInputs = reshape(string(method.InputNames), 1, []);
    list(end+1) = struct('class', mc.Name, 'name', method.Name, ... %#ok<AGROW>
        'inputNames', {cellstr(allInputs(2:end))}, ...
        'outputNames', {cellstr(outputNames)}, ...
        'exported', isempty(reason), 'reason', reason);
end
end

function [value, id, message, byNode] = evaluate(obj, method, args, nodes, tail, nz, config)
% One call of one method of one state: its value, error identifier, message,
% and whether it was built node by node. The call gets ARGS, then NODES (the
% node index, or nothing for the method's own), then TAIL (the value of a
% flag, or nothing).
value = [];
id = '';
message = '';
byNode = false;

outputCount = max(1, numel(method.outputNames));
try
    outputs = cell(1, outputCount);
    [outputs{1:outputCount}] = callFresh(obj, method.name, [args nodes tail], config);
    value = packOutputs(outputs, method.outputNames);
catch wholeError
    id = wholeError.identifier;
    message = wholeError.message;
    if ~hasInput(method, 'zIdx') || ~isfinite(nz)
        return
    end
    [nodeValue, nodeId] = evaluatePerNode(obj, method, args, tail, nz, config);
    if isempty(nodeId)
        value = nodeValue;
        id = '';
        message = '';
        byNode = true;
    end
end
end

function [value, id, message] = evaluatePerNode(obj, method, args, tail, nz, config)
% The value of a method built from one call per node, with TAIL after the node
% index, or [] with the error of the first node that failed.
value = [];
id = '';
message = '';
outputCount = max(1, numel(method.outputNames));
try
    outputs = nodeByNodeOutputs(obj, method, args, tail, nz, outputCount, config);
    value = packOutputs(outputs, method.outputNames);
catch nodeError
    id = nodeError.identifier;
    message = nodeError.message;
end
end

function varargout = callFresh(obj, name, args, config)
% NAME of OBJ with ARGS, the object and every object among ARGS replaced by a
% copy when their class is one of config.copyClasses.
args = cellfun(@(a) freshCopy(a, config), args, 'UniformOutput', false);
if ~isempty(config.parent) && isOfClass(config.parent, config.copyClasses)
    parent = copy(config.parent);
    target = parent.(config.childName);
else
    target = freshCopy(obj, config);
end
[varargout{1:nargout}] = feval(name, target, args{:});
end

function value = freshCopy(value, config)
if isobject(value) && isscalar(value) && isOfClass(value, config.copyClasses)
    value = copy(value);
end
end

function flag = flagOf(method, config)
% The flag of a method whose last two inputs are zIdx and one of the flags, or
% "".
flag = "";
names = reshape(string(method.inputNames), 1, []);
if numel(names) >= 2 && names(end-1) == "zIdx" && isfield(config.flags, char(names(end)))
    flag = names(end);
end
end

function [args, id, message] = givenInputs(method, previous, twall, partner, config)
% The inputs of a call, in declared order, without the trailing ones that are
% left out (zIdx, skipAdjustments and the flags); id and message say why they
% cannot be given.
args = {};
id = '';
message = '';
names = reshape(string(method.inputNames), 1, []);
while ~isempty(names) && any(names(end) == config.omitted)
    names(end) = [];
end
for k = 1:numel(names)
    if names(k) == "twall"
        if isempty(twall)
            id = 'References:NoWallTemperature';
            message = 'TWALL gave no value for this state';
            return
        end
        args{end+1} = twall; %#ok<AGROW>
    elseif names(k) == "UPold" || names(k) == "MCTold"
        field = extractBefore(names(k), "old");
        if isempty(previous)
            id = 'References:NoPreviousState';
            message = 'the first stored state of a root has no previous state';
            return
        end
        if ~isfield(previous.values, field) || ~isempty(previous.errorId.(field))
            id = 'References:NoPreviousState';
            message = sprintf('%s of the previous state is not available', field);
            return
        end
        args{end+1} = previous.values.(field); %#ok<AGROW>
    elseif any(names(k) == config.partnerInputs)
        if isempty(partner)
            id = 'References:NoPartner';
            message = 'the state has no other phase to give';
            return
        end
        args{end+1} = partner; %#ok<AGROW>
    end
end
end

function tf = hasInput(method, name)
tf = any(strcmp(method.inputNames, name));
end

function value = packOutputs(outputs, outputNames)
% One output stays as it is; several become a struct by their declared names.
if numel(outputs) == 1
    value = outputs{1};
else
    names = cellstr(matlab.lang.makeValidName(string(outputNames)));
    value = cell2struct(reshape(outputs, 1, []), reshape(names, 1, []), 2);
end
end

function outputs = nodeByNodeOutputs(obj, method, args, tail, nz, outputCount, config)
% One call per node; the node index goes where zIdx stands (after the other
% inputs), then TAIL, and every numeric input with nz rows gives that node's
% row.
parts = cell(nz, outputCount);
for node = 1:nz
    nodeArgs = cellfun(@(a) rowOf(a, node, nz), args, 'UniformOutput', false);
    nodeOutputs = cell(1, outputCount);
    [nodeOutputs{1:outputCount}] = callFresh(obj, method.name, ...
        [nodeArgs {node} tail], config);
    parts(node, :) = nodeOutputs;
end
outputs = cell(1, outputCount);
for j = 1:outputCount
    column = parts(:, j);
    if ~all(cellfun(@(v) isnumeric(v) || islogical(v), column))
        error('References:NodeByNodeNotNumeric', ...
            'Output %d of %s is not numeric, so the nodes cannot be stacked', j, method.name);
    end
    outputs{j} = vertcat(column{:});
end
end

function a = rowOf(a, node, nz)
if isnumeric(a) && size(a, 1) == nz
    a = a(node, :);
end
end

function [seen, methods] = addMethods(seen, methods, className, list)
% The methods of a class are listed once, however many states there are.
if any(seen == string(className))
    return
end
seen(end+1) = string(className);
if ~isempty(list)
    methods = [methods, list];
end
end

function printSummary(derived)
fprintf('exportDerived: %d method(s) found, %d exported\n', ...
    numel(derived.methods), sum([derived.methods.exported]));
for name = reshape(string(fieldnames(derived)), 1, [])
    if name == "methods"
        continue
    end
    states = derived.(name);
    failures = strings(1, 0);
    for k = 1:numel(states)
        failures = [failures, failedMethods(states(k).errorId)]; %#ok<AGROW>
        for extra = ["variants" "perNode"]
            if isfield(states(k), extra)
                failures = [failures, failedMethods( ...
                    states(k).(extra).errorId, extra)]; %#ok<AGROW>
            end
        end
        for child = reshape(string(fieldnames(states(k).children)), 1, [])
            failures = [failures, failedMethods(states(k).children.(child).errorId, child)]; %#ok<AGROW>
        end
    end
    fprintf('  %s: %d state(s), %d failed call(s)', name, numel(states), numel(failures));
    if ~isempty(failures)
        fprintf(': %s', strjoin(unique(failures), ', '));
    end
    fprintf('\n');
end
end

function names = failedMethods(errorId, prefix)
% The methods with a real error (not a missing previous state), as a string row.
if nargin < 2
    prefix = "";
end
names = strings(1, 0);
for name = reshape(string(fieldnames(errorId)), 1, [])
    id = errorId.(name);
    if ~isempty(id) && ~strcmp(id, 'References:NoPreviousState')
        label = name;
        if strlength(prefix) > 0
            label = prefix + "." + name;
        end
        names(end+1) = label; %#ok<AGROW>
    end
end
end
