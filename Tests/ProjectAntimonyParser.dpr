program ProjectAntimonyParser;

{$APPTYPE CONSOLE}

{$R *.res}


uses
  Classes,
  SysUtils,
  uAntimonyTypes in 'uAntimonyTypes.pas',
  uAntimonyLexer in 'uAntimonyLexer.pas',
  uAntimonyParser in 'uAntimonyParser.pas',
  uAntimonyMain in 'uAntimonyMain.pas',
  uAntimonyExpressionParser in 'uAntimonyExpressionParser.pas';

procedure TestLexer;
var
  Lexer: TAntimonyLexer;
  Tokens: TArray<TToken>;
  I: Integer;
  Source: string;
begin
  WriteLn('=== Testing Lexer ===');
  Source := 'A + B -> C; k1 * A * B';

  Lexer := TAntimonyLexer.Create(Source);
  try
    Tokens := Lexer.Tokenize;

    WriteLn('Source: ', Source);
    WriteLn('Tokens:');
    for I := 0 to High(Tokens) do
    begin
      WriteLn(Format('  %d: %s = "%s" (Line: %d, Col: %d)',
        [I, TokenTypeToString(Tokens[I].TokenType), Tokens[I].Value,
         Tokens[I].Line, Tokens[I].Column]));
    end;
  finally
    Lexer.Free;
  end;
  WriteLn;
end;

procedure TestSimpleModel;
var
  Processor: TAntimonyProcessor;
  Model: TAntimonyModel;
  Source: string;
  Errors: TArray<String>;
  I: Integer;
begin
  WriteLn('=== Testing Simple Model ===');

  Source :=
    'model SimpleModel' + sLineBreak +
    '  compartment cell = 1.0;' + sLineBreak +
    '  species A in cell = 10.0;' + sLineBreak +
    '  species B in cell = 0.0;' + sLineBreak +
    '  parameter k1 = 0.1;' + sLineBreak +
    '  ' + sLineBreak +
    '  R1: A -> B; k1 * A;' + sLineBreak +
    'end';

  WriteLn('Source:');
  WriteLn(Source);
  WriteLn;

  Processor := TAntimonyProcessor.Create;
  try
    try
      Model := Processor.ParseFromString(Source);

      WriteLn('Parsed successfully!');
      WriteLn('Model name: ', Model.Name);
      WriteLn('Compartments: ', Model.Compartments.Count);
      WriteLn('Species: ', Model.Species.Count);
      WriteLn('Parameters: ', Model.Parameters.Count);
      WriteLn('Reactions: ', Model.Reactions.Count);
      WriteLn;

      // Validate model
      if Processor.ValidateModel(Model) then
        WriteLn('Model validation: PASSED')
      else
      begin
        WriteLn('Model validation: FAILED');
        Errors := Processor.GetValidationErrors(Model);
        for I := 0 to High(Errors) do
          WriteLn('  Error: ', Errors[I]);
      end;
      WriteLn;

      // Convert back to string
      WriteLn('Generated Antimony code:');
      WriteLn(Processor.ModelToString(Model));

    except
      on E: EAntimonyParserError do
        WriteLn('Parser error: ', E.Message);
      on E: Exception do
        WriteLn('Unexpected error: ', E.Message);
    end;
  finally
    Processor.Free;
  end;
end;

procedure TestComplexModel;
var
  Processor: TAntimonyProcessor;
  Model: TAntimonyModel;
  Source: string;
begin
  WriteLn('=== Testing Complex Model ===');

  Source :=
    'model EnzymeKinetics' + sLineBreak +
    '  // Compartments' + sLineBreak +
    '  compartment cytoplasm = 1.0;' + sLineBreak +
    '  ' + sLineBreak +
    '  // Species' + sLineBreak +
    '  species S in cytoplasm = 100.0;' + sLineBreak +
    '  species E in cytoplasm = 10.0;' + sLineBreak +
    '  species ES in cytoplasm = 0.0;' + sLineBreak +
    '  species P in cytoplasm = 0.0;' + sLineBreak +
    '  $ATP in cytoplasm = 1000.0;' + sLineBreak +
    '  ' + sLineBreak +
    '  // Parameters' + sLineBreak +
    '  kf = 1.0;' + sLineBreak +
    '  kr = 0.1;' + sLineBreak +
    '  kcat = 0.5;' + sLineBreak +
    '  Km = 50.0;' + sLineBreak +
    '  ' + sLineBreak +
    '  // Reactions' + sLineBreak +
    '  R1: S + E <-> ES; kf * S * E - kr * ES;' + sLineBreak +
    '  R2: ES -> E + P; kcat * ES;' + sLineBreak +
    '  ' + sLineBreak +
    '  // Assignments' + sLineBreak +
    '  v_max = kcat * E;' + sLineBreak +
    'end';

  WriteLn('Source:');
  WriteLn(Source);
  WriteLn;

  Processor := TAntimonyProcessor.Create;
  try
    try
      Model := Processor.ParseFromString(Source);

      WriteLn('Parsed successfully!');
      WriteLn('Model details:');
      WriteLn('  Name: ', Model.Name);
      WriteLn('  Compartments: ', Model.Compartments.Count);
      WriteLn('  Species: ', Model.Species.Count);
      WriteLn('  Parameters: ', Model.Parameters.Count);
      WriteLn('  Reactions: ', Model.Reactions.Count);
      WriteLn('  Assignments: ', Model.Assignments.Count);
      WriteLn;

      // Show species details
      WriteLn('Species details:');
      var I: Integer;
      for I := 0 to Model.Species.Count - 1 do
      begin
        var Species := Model.Species[I];
        WriteLn(Format('  %s: initial=%g, boundary=%s, compartment=%s',
          [Species.Name, Species.InitialValue,
           BoolToStr(Species.IsBoundary, True), Species.Compartment]));
      end;
      WriteLn;

      // Show reaction details
      WriteLn('Reaction details:');
      for I := 0 to Model.Reactions.Count - 1 do
      begin
        var Reaction := Model.Reactions[I];
        WriteLn(Format('  %s: reversible=%s, kinetic_law="%s"',
          [Reaction.Name, BoolToStr(Reaction.IsReversible, True), Reaction.KineticLaw]));
      end;
      WriteLn;

    except
      on E: EAntimonyParserError do
        WriteLn('Parser error: ', E.Message);
      on E: Exception do
        WriteLn('Unexpected error: ', E.Message);
    end;
  finally
    Processor.Free;
  end;
end;

procedure TestErrorHandling;
var
  Processor: TAntimonyProcessor;
  Source: string;
begin
  WriteLn('=== Testing Error Handling ===');

  // Test with syntax error
  Source := 'A + B -> ; // Missing product';

  WriteLn('Testing syntax error with: ', Source);

  Processor := TAntimonyProcessor.Create;
  try
    try
      Processor.ParseFromString(Source);
      WriteLn('Unexpected: No error occurred!');
    except
      on E: EAntimonyParserError do
        WriteLn('Expected parser error caught: ', E.Message);
      on E: Exception do
        WriteLn('Unexpected error: ', E.Message);
    end;
  finally
    Processor.Free;
  end;
  WriteLn;
end;

procedure TestnamedReaction;
var
  Processor: TAntimonyProcessor;
  Source: string;
begin
  WriteLn('=== Testing Error Handling ===');

  // Test with syntax error
  Source := 'J1: A + B ->C; // Missing product';

  WriteLn('Testing syntax error with: ', Source);

  Processor := TAntimonyProcessor.Create;
  try
    try
      Processor.ParseFromString(Source);
      WriteLn('Unexpected: No error occurred!');
    except
      on E: EAntimonyParserError do
        WriteLn('Expected parser error caught: ', E.Message);
      on E: Exception do
        WriteLn('Unexpected error: ', E.Message);
    end;
  finally
    Processor.Free;
  end;
  WriteLn;
end;


begin
  WriteLn('Antimony Parser Example');
  WriteLn('=======================');
  WriteLn;

  try
    TestLexer;
    TestSimpleModel;
    TestComplexModel;
    TestErrorHandling;
    TestNamedReaction;

    WriteLn('All tests completed.');
  except
    on E: Exception do
      WriteLn('Fatal error: ', E.Message);
  end;

  WriteLn;
  WriteLn('Press Enter to exit...');
  ReadLn;
end.
