unit uAntimonyMain;

interface

uses
  Classes, SysUtils,
  uAntimonyTypes,
  uAntimonyLexer,
  uAntimonyParser;

type
  // Main interface for the Antimony parser
  TAntimonyProcessor = class
  private
    FModel: TAntimonyModel;
  public
    constructor Create;
    destructor Destroy; override;

    // Parse from string
    function ParseFromString(const ASource: string): TAntimonyModel;

    // Parse from file
    function ParseFromFile(const AFileName: string): TAntimonyModel;

    // Convert model to string representation
    function ModelToString(AModel: TAntimonyModel): string;

    // Validate model
    function ValidateModel(AModel: TAntimonyModel): Boolean;
    function GetValidationErrors(AModel: TAntimonyModel): TArray<string>;

    property Model: TAntimonyModel read FModel;
  end;

  // Utility functions
  function TokenTypeToString(ATokenType: TTokenType): string;
  function KeywordToString(AKeyword: TAntimonyKeyword): string;

implementation

const
  TokenTypeNames: array[TTokenType] of string = (
    'Identifier', 'Number', 'String', 'Arrow', 'BiArrow', 'Semicolon',
    'Colon', 'ColonEquals', 'Comma', 'Plus', 'Minus', 'Asterisk', 'LeftParen', 'RightParen',
    'Equals', 'Dollar', 'Keyword', 'EOF', 'Unknown'
  );

  KeywordNames: array[TAntimonyKeyword] of string = (
    'function', 'model', 'end', 'compartment', 'species',
    'reaction', 'at', 'in', 'is', 'var', 'const', 'unit'
  );

function TokenTypeToString(ATokenType: TTokenType): string;
begin
  Result := TokenTypeNames[ATokenType];
end;

function KeywordToString(AKeyword: TAntimonyKeyword): string;
begin
  Result := KeywordNames[AKeyword];
end;

// TAntimonyProcessor implementation

constructor TAntimonyProcessor.Create;
begin
  inherited Create;
  FModel := nil;
end;

destructor TAntimonyProcessor.Destroy;
begin
  FModel.Free;
  inherited Destroy;
end;

function TAntimonyProcessor.ParseFromString(const ASource: string): TAntimonyModel;
var
  Lexer: TAntimonyLexer;
  Parser: TAntimonyParser;
begin
  Result := nil;
  Lexer := TAntimonyLexer.Create(ASource);
  try
    Parser := TAntimonyParser.Create(Lexer);
    try
      Result := Parser.Parse;

      // Store the model
      FModel.Free;
      FModel := Result;

    finally
      Parser.Free;
    end;
  finally
    Lexer.Free;
  end;
end;

function TAntimonyProcessor.ParseFromFile(const AFileName: string): TAntimonyModel;
var
  FileContent: TStringList;
  Source: string;
begin
  if not FileExists(AFileName) then
    raise EAntimonyParserError.Create('File not found: ' + AFileName, 0, 0);

  FileContent := TStringList.Create;
  try
    FileContent.LoadFromFile(AFileName);
    Source := FileContent.Text;
    Result := ParseFromString(Source);
  finally
    FileContent.Free;
  end;
end;

function TAntimonyProcessor.ModelToString(AModel: TAntimonyModel): string;
var
  Output: TStringList;
  I, J: Integer;
  Species: TAntimonySpecies;
  Parameter: TAntimonyParameter;
  Compartment: TAntimonyCompartment;
  Reaction: TAntimonyReaction;
  Assignment: TAntimonyAssignment;
  Participant: TReactionParticipant;
begin
  Output := TStringList.Create;
  try
    // Model header
    if AModel.Name <> '' then
      Output.Add('model ' + AModel.Name);
    Output.Add('');

    // Compartments
    if AModel.Compartments.Count > 0 then
    begin
      Output.Add('// Compartments');
      for I := 0 to AModel.Compartments.Count - 1 do
      begin
        Compartment := AModel.Compartments[I];
        Output.Add(Format('compartment %s = %g;', [Compartment.id, Compartment.Size]));
      end;
      Output.Add('');
    end;

    // Species
    if AModel.Species.Count > 0 then
    begin
      Output.Add('// Species');
      for I := 0 to AModel.Species.Count - 1 do
      begin
        Species := AModel.Species[I];
        if Species.IsBoundary then
          Output.Add(Format('species %s = %g;', ['$' + Species.Id, Species.InitialValue]))
        else
        begin
          if Species.Compartment <> '' then
            Output.Add(Format('species %s in %s = %g;', [Species.Id, Species.Compartment, Species.InitialValue]))
          else
            Output.Add(Format('species %s = %g;', [Species.Id, Species.InitialValue]));
        end;
      end;
      Output.Add('');
    end;

    // Reactions
    if AModel.Reactions.Count > 0 then
    begin
      Output.Add('// Reactions');
      for I := 0 to AModel.Reactions.Count - 1 do
      begin
        Reaction := AModel.Reactions[I];

        // Build reaction string
        var ReactionStr := Reaction.Id + ': ';

        // Reactants
        for J := 0 to Reaction.Reactants.Count - 1 do
        begin
          Participant := Reaction.Reactants[J];
          if J > 0 then
            ReactionStr := ReactionStr + ' + ';
          if Participant.Stoichiometry <> 1.0 then
            ReactionStr := ReactionStr + FloatToStr(Participant.Stoichiometry) + ' * ';
          ReactionStr := ReactionStr + Participant.SpeciesName;
        end;

        // Arrow
        if Reaction.IsReversible then
          ReactionStr := ReactionStr + ' -> '
        else
          ReactionStr := ReactionStr + ' <-> ';

        // Products
        for J := 0 to Reaction.Products.Count - 1 do
        begin
          Participant := Reaction.Products[J];
          if J > 0 then
            ReactionStr := ReactionStr + ' + ';
          if Participant.Stoichiometry <> 1.0 then
            ReactionStr := ReactionStr + FloatToStr(Participant.Stoichiometry) + ' * ';
          ReactionStr := ReactionStr + Participant.SpeciesName;
        end;

        // Kinetic law
        if Reaction.KineticLaw <> '' then
          ReactionStr := ReactionStr + '; ' + Reaction.KineticLaw;

        Output.Add(ReactionStr + ';');
      end;
      Output.Add('');
    end;

    // Assignments
    if AModel.Assignments.Count > 0 then
    begin
      Output.Add('// Assignments');
      for I := 0 to AModel.Assignments.Count - 1 do
      begin
        Assignment := AModel.Assignments[I];
        Output.Add(Format('%s = %s;', [Assignment.Variable, Assignment.Expression]));
      end;
      Output.Add('');
    end;

    if AModel.Name <> '' then
      Output.Add('end');

    Result := Output.Text;
  finally
    Output.Free;
  end;
end;

function TAntimonyProcessor.ValidateModel(AModel: TAntimonyModel): Boolean;
var
  Errors: TArray<string>;
begin
  Errors := GetValidationErrors(AModel);
  Result := Length(Errors) = 0;
end;

function TAntimonyProcessor.GetValidationErrors(AModel: TAntimonyModel): TArray<string>;
var
  Errors: TStringList;
  I, J: Integer;
  Species: TAntimonySpecies;
  Reaction: TAntimonyReaction;
  Participant: TReactionParticipant;
  SpeciesNames: TStringList;

  function FindSpecies(const AId: string): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    for K := 0 to AModel.Species.Count - 1 do
    begin
      if SameText(AModel.Species[K].Id, AId) then
      begin
        Result := True;
        Break;
      end;
    end;
  end;

begin
  Errors := TStringList.Create;
  SpeciesNames := TStringList.Create;
  try
    // Collect species names
    for I := 0 to AModel.Species.Count - 1 do
      SpeciesNames.Add(AModel.Species[I].Id);

    // Check for duplicate species names
    for I := 0 to SpeciesNames.Count - 1 do
    begin
      for J := I + 1 to SpeciesNames.Count - 1 do
      begin
        if SameText(SpeciesNames[I], SpeciesNames[J]) then
          Errors.Add('Duplicate species name: ' + SpeciesNames[I]);
      end;
    end;

    // Check species properties
    for I := 0 to AModel.Species.Count - 1 do
    begin
      Species := AModel.Species[I];
      if Species.id = '' then
        Errors.Add('Species with empty name at index ' + IntToStr(I));
      if Species.InitialValue < 0 then
        Errors.Add('Negative initial value for species: ' + Species.Id);
    end;

    // Check reactions
    for I := 0 to AModel.Reactions.Count - 1 do
    begin
      Reaction := AModel.Reactions[I];

      // Check reactants
      for J := 0 to Reaction.Reactants.Count - 1 do
      begin
        Participant := Reaction.Reactants[J];
        if not FindSpecies(Participant.SpeciesName) then
          Errors.Add(Format('Unknown species "%s" in reaction "%s" reactants',
            [Participant.SpeciesName, Reaction.Id]));
        if Participant.Stoichiometry <= 0 then
          Errors.Add(Format('Invalid stoichiometry %g for species "%s" in reaction "%s"',
            [Participant.Stoichiometry, Participant.SpeciesName, Reaction.Id]));
      end;

      // Check products
      for J := 0 to Reaction.Products.Count - 1 do
      begin
        Participant := Reaction.Products[J];
        if not FindSpecies(Participant.SpeciesName) then
          Errors.Add(Format('Unknown species "%s" in reaction "%s" products',
            [Participant.SpeciesName, Reaction.id]));
        if Participant.Stoichiometry <= 0 then
          Errors.Add(Format('Invalid stoichiometry %g for species "%s" in reaction "%s"',
            [Participant.Stoichiometry, Participant.SpeciesName, Reaction.Id]));
      end;
    end;

    Result := Errors.ToStringArray;
  finally
    Errors.Free;
    SpeciesNames.Free;
  end;
end;

end.
