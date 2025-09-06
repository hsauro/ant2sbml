program ant2sbml;

// ----------------------------------------------------------------------------
// Antimony to SBML converter created in collaboton with
// Claude Sonnet 4 (Sept 4th, 2025)
//
// Antimony support includes:
//   1. Compartments
//   2. Reactions with stoichiometry, boundary species and aribrary rate laws.
//   3. Simple assignments
//  eg
//
// J1: $A -> B; Vm*A/(Km + A)
// k1 = 0.1; A = 5
//
// Human Author: Herbert M Sauro
//
// Version 1.0
//
// MIT License
//
// ----------------------------------------------------------------------------

{$APPTYPE CONSOLE}

{$R *.res}

uses
  System.SysUtils,
  System.StrUtils,
  IOUtils,
  uAntimonyExpressionParser in '..\AntimonyLibrary\uAntimonyExpressionParser.pas',
  uAntimonyLexer in '..\AntimonyLibrary\uAntimonyLexer.pas',
  uAntimonyMain in '..\AntimonyLibrary\uAntimonyMain.pas',
  uAntimonyParser in '..\AntimonyLibrary\uAntimonyParser.pas',
  uAntimonyTypes in '..\AntimonyLibrary\uAntimonyTypes.pas',
  uLibSBMLBindings in '..\AntimonyLibrary\uLibSBMLBindings.pas',
  uLibSBMLHelpers in '..\AntimonyLibrary\uLibSBMLHelpers.pas',
  uGenerateSBML in '..\AntimonyLibrary\uGenerateSBML.pas';

const
     VERSION = '1.0';

var i : integer;
    verbose : Boolean;

procedure LoadAntimony (Filename : string);
var
  Processor: TAntimonyProcessor;
  Model: TAntimonyModel;
  Source : string;
  Errors: TArray<String>;
  i : integer;
  SBMLStr: string;
begin
  writeln ('Processing: ' + FileName);
  Processor := TAntimonyProcessor.Create;
  try
    try
      Source := TFile.ReadAllText(FileName);
      Model := Processor.ParseFromString(Source);

      SBMLStr := GenerateSBML (Model);

      TFile.WriteAllText(ChangeFileExt(FileName, '.xml'), SBMLStr);

      if verbose then
         begin
         WriteLn('Parsed successfully!');
         WriteLn('Model name: ', Model.Name);
         WriteLn('Compartments: ', Model.Compartments.Count);
         WriteLn('Species: ', Model.Species.Count);
         WriteLn('Parameters: ', Model.Assignments.Count);
         WriteLn('Reactions: ', Model.Reactions.Count);
         WriteLn;
         end;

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

      if verbose then
         begin
         // Convert back to string
         WriteLn('Generated Antimony code:');
         WriteLn(Processor.ModelToString(Model));
         end;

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


procedure WriteHelp;
begin
  writeln ('Usage: ant2sbml [options] filename');
  writeln ('  Options:');
  writeln ('       -version  Print version numnber');
  writeln ('       -v        Produce verbose output');
  writeln ('       -h        Produce this message');
end;


begin
  verbose := False;
  if ParamCount = 0 then
     begin
     WriteHelp;
     exit;
     end;

  for i := 1 to ParamCount do
      if StartsText('-', ParamStr(i)) then
         begin
         if (ParamStr(i) = '-help') or (ParamStr (i) = '-h')then
            writeln ('Antimony to SBML Converter');
         if (ParamStr(i) = '-v') then
            verbose := True;
         if (ParamStr(i) = '-h') then
            WriteHelp;
         if (ParamStr(i) = '-version') then
            Writeln ('Version: ', VERSION);
         end
      else
         LoadAntimony (ParamStr(i));
  if DebugHook <> 0 then
     readln;
end.
