classdef ProfilerSampleElseif
    %PROFILERSAMPLEELSEIF A second class with known executed lines, for elseif.
    %
    %   calibrateProfiler runs it under the profiler beside
    %   Calibration.ProfilerSample and records what is reported for it in the
    %   elseif* fields. The tags in the trailing comments are those of
    %   Calibration.ProfilerSample. The three methods differ in what happens to
    %   the elseif line: its body runs (taken), its condition is false (not
    %   taken), or the if before it is true (not reached).
    %
    %   Lines without a tag are not compared. Do not move or edit a tagged line
    %   without running the tests: the tags and the code are one record.

    methods

        function out = taken(~, mode)                                      % [label:method-signature]
            if mode == 1                                                   % [ran:if-condition]
                out = 1;                                                   % [never:if-body-unused]
            elseif mode == 2                                               % [label:elseif-taken]
                out = 2;                                                   % [ran:elseif-body-taken]
            else                                                           % [label:else]
                out = 3;                                                   % [never:else-body-unused]
            end                                                            % [label:end-of-if]
        end                                                                % [label:end-of-function]

        function out = notTaken(~, mode)                                   % [label:method-signature]
            if mode == 1                                                   % [ran:if-condition]
                out = 1;                                                   % [never:if-body-unused]
            elseif mode == 2                                               % [label:elseif-not-taken]
                out = 2;                                                   % [never:elseif-body-unused]
            else                                                           % [label:else]
                out = 3;                                                   % [ran:else-body-taken]
            end                                                            % [label:end-of-if]
        end                                                                % [label:end-of-function]

        function out = notReached(~, mode)                                 % [label:method-signature]
            if mode == 1                                                   % [ran:if-condition]
                out = 1;                                                   % [ran:if-body-taken]
            elseif mode == 2                                               % [label:elseif-not-reached]
                out = 2;                                                   % [never:elseif-body-unused]
            else                                                           % [label:else]
                out = 3;                                                   % [never:else-body-unused]
            end                                                            % [label:end-of-if]
        end                                                                % [label:end-of-function]

    end

end
