classdef JsonTest < matlab.unittest.TestCase
    % JsonTest  The JSON reader and writer of the generated code.
    properties (TestParameter)
        Same = struct( ...
            'odd_names', '{"":0,"1st":2,"addr:street":"Main"}', ...
            'lists_of_one', '[[1],["a"],[[true]]]', ...
            'empty', '[[],{},"",null,false]', ...
            'escapes', '"quote \" backslash \\ line \u000a"', ...
            'numbers', '[0,-1.5,0.1,1e-07,0.30000000000000004,9007199254740991,1e+20]')
        NotJson = struct( ...
            'nothing', '', 'two', '1 2', 'open_list', '[1', 'open_object', '{"a":1', ...
            'no_value', '{"a":}', 'no_name', '{1:2}', 'last_comma', '[1,]', ...
            'word', 'nil', 'open_text', '"a', 'zeros', '01', 'escape', '"\x"')
    end
    methods (Test)
        function readAndWrittenBackIsTheSame(testCase, Same)
            value = audiom.internal.Reader.parse(Same);
            testCase.verifyEqual(audiom.internal.Writer.json(value, 'it'), Same)
        end

        function valuesHaveTheirOwnTypes(testCase)
            value = audiom.internal.Reader.parse(sprintf( ...
                ' { "addr:street" : "\\u00e9\\ud83d\\ude00\\/" ,\n\t"none" : null , "list" : [ 1 , "a" ] } '));
            testCase.verifyEqual(value('addr:street'), string(char([233 55357 56832 47])))
            testCase.verifyClass(value('none'), 'audiom.Null')
            testCase.verifyEqual(value('list'), {1, "a"})
        end

        function whatIsNotJsonIsRefused(testCase, NotJson)
            testCase.verifyError(@() audiom.internal.Reader.parse(NotJson), 'audiom:invalid')
            testCase.verifyError(@() audiom.JsonText(NotJson), 'audiom:invalid')
        end

        function coordinatesAreRowsOfAMatrix(testCase)
            text = '[[-89.4,43.07],[-89.5,43]]';
            points = audiom.internal.Reader.tuples(audiom.internal.Reader.parse(text), 2, 'it');
            testCase.verifyEqual(points, [-89.4 43.07; -89.5 43])
            testCase.verifyEqual(audiom.internal.Writer.tuples(points, 2, 'it'), text)
            testCase.verifyEqual(audiom.internal.Writer.tuples([1 2], 2, 'it'), '[[1,2]]')
            testCase.verifyEqual(audiom.internal.Writer.tuples(zeros(0, 2), 2, 'it'), '[]')
            testCase.verifyEqual(audiom.internal.Writer.tuple([1 2 3 4], 4, 'it'), '[1,2,3,4]')
            testCase.verifyError(@() audiom.internal.Writer.tuples([1 NaN], 2, 'it'), 'audiom:invalid')
            testCase.verifyError(@() audiom.internal.Writer.tuples([1 2 3], 2, 'it'), 'audiom:invalid')
        end

        function wholeNumbersKeepEveryDigit(testCase)
            testCase.verifyEqual(audiom.internal.Writer.json(intmax('int64'), 'it'), '9223372036854775807')
        end

        function listsTakeCellsAndArrays(testCase)
            write = @(item) audiom.internal.Writer.text(item, 'it');
            testCase.verifyEqual(audiom.internal.Writer.list({'a', "b"}, write, 'it'), '["a","b"]')
            testCase.verifyEqual(audiom.internal.Writer.list(["a", "b"], write, 'it'), '["a","b"]')
            testCase.verifyEqual(audiom.internal.Writer.list("a", write, 'it'), '["a"]')
            testCase.verifyEqual(audiom.internal.Writer.list([], write, 'it'), '[]')
            testCase.verifyError(@() audiom.internal.Writer.list('ab', write, 'it'), 'audiom:invalid')
        end

        function whatJsonCannotHoldIsRefused(testCase)
            for value = {NaN, Inf, [1 2], [], missing, struct('a', 1), string(missing)}
                testCase.verifyError(@() audiom.internal.Writer.json(value{1}, 'it'), 'audiom:invalid')
            end
        end
    end
end
