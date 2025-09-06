unit uAntimonyParser;

interface

uses
  Classes, SysUtils,
  System.TypInfo,
  Generics.Collections,
  uAntimonyTypes,
  uAntimonyLexer,
  uAntimonyExpressionParser;

type
  // Parser for Antimony language
  TAntimonyParser = class
  private
    FLexer: TAntimonyLexer;
    FTokens: TArray<TToken>;
    FPosition: Integer;
    FCurrentToken: TToken;

    procedure NextToken;
    function CurrentToken: TToken;
    function PeekToken: TToken;
    function Match(ATokenType: TTokenType): Boolean; overload;
    function Match(AKeyword: TAntimonyKeyword): Boolean; overload;
    function Consume(ATokenType: TTokenType; const AErrorMsg: string = ''): TToken; overload;
    function Consume(AKeyword: TAntimonyKeyword; const AErrorMsg: string = ''): TToken; overload;
    function IsAtEnd: Boolean;
    procedure Error(const AMessage: string);

    // Expression parsing helper
    function ParseExpression: string;
    function FindExpressionEnd: Integer;

    // Parsing methods
    function ParseModel: TAntimonyModel;
    procedure ParseStatement(AModel: TAntimonyModel);
    procedure ParseSpeciesDeclaration(AModel: TAntimonyModel);
    procedure ParseCompartmentDeclaration(AModel: TAntimonyModel);
    procedure ParseReaction(AModel: TAntimonyModel);
    procedure ParseAssignment(AModel: TAntimonyModel);
    procedure ParseAssignmentRule(AModel: TAntimonyModel);
    function ParseReactionParticipants: TArray<TReactionParticipant>;
    function ParseNumber: Double;
    function ParseIdentifierList: TArray<string>;

  public
    constructor Create(ALexer: TAntimonyLexer);
    destructor Destroy; override;
    function Parse: TAntimonyModel;
  end;

implementation

constructor TAntimonyParser.Create(ALexer: TAntimonyLexer);
begin
  inherited Create;
  FLexer := ALexer;
  FTokens := FLexer.Tokenize;
  FPosition := 0;
  if Length(FTokens) > 0 then
    FCurrentToken := FTokens[0];
end;

destructor TAntimonyParser.Destroy;
begin
  // Note: FLexer is not owned by parser
  inherited Destroy;
end;

procedure TAntimonyParser.NextToken;
begin
  Inc(FPosition);
  if FPosition < Length(FTokens) then
    FCurrentToken := FTokens[FPosition];
end;

function TAntimonyParser.CurrentToken: TToken;
begin
  if FPosition < Length(FTokens) then
    Result := FTokens[FPosition]
  else
  begin
    // Return EOF token
    Result.TokenType := ttEOF;
    Result.Value := '';
    Result.Line := 0;
    Result.Column := 0;
  end;
end;

function TAntimonyParser.PeekToken: TToken;
begin
  if FPosition + 1 < Length(FTokens) then
    Result := FTokens[FPosition + 1]
  else
  begin
    // Return EOF token
    Result.TokenType := ttEOF;
    Result.Value := '';
    Result.Line := 0;
    Result.Column := 0;
  end;
end;

function TAntimonyParser.Match(ATokenType: TTokenType): Boolean;
begin
  Result := CurrentToken.TokenType = ATokenType;
end;

function TAntimonyParser.Match(AKeyword: TAntimonyKeyword): Boolean;
begin
  Result := (CurrentToken.TokenType = ttKeyword) and (CurrentToken.Keyword = AKeyword);
end;

function TAntimonyParser.Consume(ATokenType: TTokenType; const AErrorMsg: string): TToken;
begin
  if Match(ATokenType) then
  begin
    Result := CurrentToken;
    NextToken;
  end
  else
  begin
    if AErrorMsg <> '' then
      Error(AErrorMsg)
    else
      Error(Format('Expected token type %s, got %s', [GetEnumName(TypeInfo(TTokenType), Ord(ATokenType)), CurrentToken.Value]));
    Result := CurrentToken; // fallback
  end;
end;

function TAntimonyParser.Consume(AKeyword: TAntimonyKeyword; const AErrorMsg: string): TToken;
begin
  if Match(AKeyword) then
  begin
    Result := CurrentToken;
    NextToken;
  end
  else
  begin
    if AErrorMsg <> '' then
      Error(AErrorMsg)
    else
      Error(Format('Expected keyword %s', [GetEnumName(TypeInfo(TAntimonyKeyword), Ord(AKeyword))]));
    Result := CurrentToken; // fallback
  end;
end;

function TAntimonyParser.IsAtEnd: Boolean;
begin
  Result := Match(ttEOF);
end;

procedure TAntimonyParser.Error(const AMessage: string);
begin
  raise EAntimonyParserError.Create(AMessage, CurrentToken.Line, CurrentToken.Column);
end;

function TAntimonyParser.FindExpressionEnd: Integer;
var
  I: Integer;
  ParenCount: Integer;
begin
  Result := FPosition;
  ParenCount := 0;

  for I := FPosition to High(FTokens) do
  begin
    case FTokens[I].TokenType of
      ttLeftParen:
        Inc(ParenCount);
      ttRightParen:
        begin
          Dec(ParenCount);
          if ParenCount < 0 then
          begin
            Result := I;
            Exit;
          end;
        end;
      ttSemicolon, ttEOF:
        begin
          if ParenCount = 0 then
          begin
            Result := I;
            Exit;
          end;
        end;
    end;
  end;
end;

function TAntimonyParser.ParseExpression: string;
var
  ExprParser: TAntimonyExpressionParser;
  ExprTokens: TArray<TToken>;
  EndPos: Integer;
  I: Integer;
begin
  // Find the end of the expression
  EndPos := FindExpressionEnd;

  // Extract tokens for the expression
  SetLength(ExprTokens, EndPos - FPosition + 1);
  for I := FPosition to EndPos - 1 do
    ExprTokens[I - FPosition] := FTokens[I];

  // Add EOF token to mark end of expression
  ExprTokens[High(ExprTokens)].TokenType := ttEOF;
  ExprTokens[High(ExprTokens)].Value := '';

  try
    ExprParser := TAntimonyExpressionParser.Create(ExprTokens, 0);
    try
      Result := ExprParser.ParseToString;

      // Advance main parser position
      FPosition := FPosition + ExprParser.Position;
      if FPosition < Length(FTokens) then
        FCurrentToken := FTokens[FPosition];
    finally
      ExprParser.Free;
    end;
  except
    on E: EAntimonyExpressionError do
    begin
      // Re-raise with adjusted line/column information
      raise EAntimonyParserError.Create('Expression error: ' + E.Message,
                                       CurrentToken.Line, CurrentToken.Column);
    end;
  end;
end;

function TAntimonyParser.Parse: TAntimonyModel;
begin
  Result := ParseModel;
end;

function TAntimonyParser.ParseModel: TAntimonyModel;
var
  ModelName: string;
begin
  // Optional model declaration
  if Match(kwModel) then
  begin
    NextToken; // consume 'model'
    if Match(ttIdentifier) then
    begin
      ModelName := CurrentToken.Value;
      NextToken;
    end
    else
      ModelName := 'anonymous';
  end
  else
    ModelName := 'anonymous';

  Result := TAntimonyModel.Create(ModelName);

  try
    // Parse statements
    while not IsAtEnd do
    begin
      ParseStatement(Result);
    end;
  except
    Result.Free;
    raise;
  end;
end;


 procedure TAntimonyParser.ParseStatement(AModel: TAntimonyModel);

  function IsReactionStart: Boolean;
  var
    SavePos: Integer;
    Token: TToken;
  begin
    Result := False;
    SavePos := FPosition;

    try
      // Handle stoichiometry at the start
      if Match(ttNumber) then
      begin
        NextToken;
        // Optional '*' after stoichiometry
        if Match(ttAsterisk) then
          NextToken;
      end;

      // Handle $ prefix for boundary species in reactions
      if Match(ttDollar) then
        NextToken;

      // Look ahead to find if this is a reaction
      // Skip the current identifier
      if Match(ttIdentifier) then
      begin
        NextToken;

        // Check for optional reaction name with colon
        if Match(ttColon) then
        begin
          Result := True;
          Exit;
        end;

        // Look for reaction pattern: species [+ species]* arrow
        while not IsAtEnd do
        begin
          Token := CurrentToken;

          if (Token.TokenType = ttArrow) or (Token.TokenType = ttBiArrow) then
          begin
            Result := True;
            Exit;
          end
          else if (Token.TokenType = ttEquals) or (Token.TokenType = ttColonEquals) then
          begin
            Result := False;
            Exit;
          end
          else if (Token.TokenType = ttSemicolon) or (Token.TokenType = ttEOF) then
          begin
            Result := False;
            Exit;
          end;

          NextToken;
        end;
      end;
    finally
      // Restore position
      FPosition := SavePos;
      if FPosition < Length(FTokens) then
        FCurrentToken := FTokens[FPosition];
    end;
  end;

  function IsSpeciesDeclarationStart: Boolean;
  var
    SavePos: Integer;
  begin
    Result := False;
    SavePos := FPosition;

    try
      // Skip $ if present
      if Match(ttDollar) then
        NextToken;

      // Check for 'species' keyword or identifier followed by assignment/in clause
      if Match(kwSpecies) then
      begin
        Result := True;
        Exit;
      end;

      if Match(ttIdentifier) then
      begin
        NextToken;
        // Check for patterns that indicate species declaration:
        // identifier = value
        // identifier in compartment
        if Match(ttEquals) or Match(kwIn) then
        begin
          Result := True;
          Exit;
        end;
      end;
    finally
      // Restore position
      FPosition := SavePos;
      if FPosition < Length(FTokens) then
        FCurrentToken := FTokens[FPosition];
    end;
  end;

begin
  case CurrentToken.TokenType of
    ttKeyword:
      case CurrentToken.Keyword of
        kwSpecies: ParseSpeciesDeclaration(AModel);
        kwCompartment: ParseCompartmentDeclaration(AModel);
        kwEnd: NextToken; // consume 'end'
      else
        Error('Unexpected keyword: ' + CurrentToken.Value);
      end;
    ttIdentifier:
      begin
        // Use lookahead to determine if this is a reaction, assignment, or assignment rule
        if IsReactionStart then
          ParseReaction(AModel)
        else if PeekToken.TokenType = ttEquals then
          ParseAssignment(AModel)
        else if PeekToken.TokenType = ttColonEquals then
          ParseAssignmentRule(AModel)
        else
          Error('Unexpected identifier: ' + CurrentToken.Value);
      end;
    ttDollar:
      begin
        // Use lookahead to determine if this is a species declaration or reaction
        if IsSpeciesDeclarationStart then
        begin
          NextToken; // consume '$'
          ParseSpeciesDeclaration(AModel);
        end
        else if IsReactionStart then
          ParseReaction(AModel)
        else
          Error('Unexpected $ token: cannot determine if species declaration or reaction');
      end;
    ttNumber:
      begin
        // Numbers at the start of a statement are likely stoichiometry in reactions
        if IsReactionStart then
          ParseReaction(AModel)
        else
          Error('Unexpected number: ' + CurrentToken.Value + ' (numbers must be part of reactions, assignments, or parameter declarations)');
      end;
  else
    if not IsAtEnd then
      Error('Unexpected token: ' + CurrentToken.Value);
  end;

  // Optional semicolon
  if Match(ttSemicolon) then
    NextToken;
end;


procedure TAntimonyParser.ParseSpeciesDeclaration(AModel: TAntimonyModel);
var
  Species: TAntimonySpecies;
  IsBoundary: Boolean;
begin
  IsBoundary := False;

  // Check if preceded by $
  if Match(ttDollar) then
  begin
    IsBoundary := True;
    NextToken;
  end;

  // Optional 'species' keyword
  if Match(kwSpecies) then
    NextToken;

  if not Match(ttIdentifier) then
    Error('Expected species name');

  Species := TAntimonySpecies.Create(CurrentToken.Value);
  Species.IsBoundary := IsBoundary;
  NextToken;

  // Optional compartment
  if Match(kwIn) then
  begin
    NextToken;
    if Match(ttIdentifier) then
    begin
      Species.Compartment := CurrentToken.Value;
      NextToken;
    end
    else
      Error('Expected compartment name after "in"');
  end;

  // Optional initial value
  if Match(ttEquals) then
  begin
    NextToken;
    Species.InitialValue := ParseNumber;
  end;

  AModel.Species.Add(Species);
end;


procedure TAntimonyParser.ParseCompartmentDeclaration(AModel: TAntimonyModel);
var
  Compartment: TAntimonyCompartment;
  CompName: string;
begin
  // Optional 'compartment' keyword
  if Match(kwCompartment) then
    NextToken;

  if not Match(ttIdentifier) then
    Error('Expected compartment name');

  CompName := CurrentToken.Value;
  NextToken;

  Compartment := TAntimonyCompartment.Create(CompName);

  // Optional size assignment
  if Match(ttEquals) then
  begin
    NextToken;
    Compartment.Size := ParseNumber;
  end;

  AModel.Compartments.Add(Compartment);
end;



// Updated ParseReaction method with proper boundary species handling:
procedure TAntimonyParser.ParseReaction(AModel: TAntimonyModel);
var
  Reaction: TAntimonyReaction;
  ReactionName: string;
  Reactants, Products: TArray<TReactionParticipant>;
  IsReversible: Boolean;
  I: Integer;

  // Helper function to ensure species exists in model
  procedure EnsureSpeciesExists(const ASpeciesName: string; AIsBoundary: Boolean);
  var
    J: Integer;
    Found: Boolean;
    NewSpecies: TAntimonySpecies;
    ExistingSpecies: TAntimonySpecies;
  begin
    Found := False;
    ExistingSpecies := nil;

    // Check if species already exists
    for J := 0 to AModel.Species.Count - 1 do
    begin
      if SameText(AModel.Species[J].Id, ASpeciesName) then
      begin
        Found := True;
        ExistingSpecies := AModel.Species[J];
        Break;
      end;
    end;

    if Found then
    begin
      // Update boundary status if this reference indicates it's a boundary species
      if AIsBoundary then
        ExistingSpecies.IsBoundary := True;
    end
    else
    begin
      // Create new species
      NewSpecies := TAntimonySpecies.Create(ASpeciesName);
      NewSpecies.InitialValue := 0.0; // Default initial value for implicit species
      NewSpecies.IsBoundary := AIsBoundary;
      AModel.Species.Add(NewSpecies);
    end;
  end;

begin
  // Optional reaction name with colon
  if Match(ttIdentifier) and (PeekToken.TokenType = ttColon) then
  begin
    ReactionName := CurrentToken.Value;
    NextToken; // consume name
    NextToken; // consume ':'
  end
  else
    ReactionName := 'R' + IntToStr(AModel.Reactions.Count + 1);

  Reaction := TAntimonyReaction.Create(ReactionName);

  try
    // Parse reactants
    if not (Match(ttArrow) or Match(ttBiArrow)) then
    begin
      Reactants := ParseReactionParticipants;
      for I := 0 to High(Reactants) do
      begin
        // Ensure each reactant species exists in the model, respecting boundary status
        EnsureSpeciesExists(Reactants[I].SpeciesName, Reactants[I].IsBoundary);
        Reaction.Reactants.Add(Reactants[I]);
      end;
    end;

    // Parse arrow
    if Match(ttArrow) then
    begin
      IsReversible := False;
      NextToken;
    end
    else if Match(ttBiArrow) then
    begin
      IsReversible := True;
      NextToken;
    end
    else
      Error('Expected irreversible reaction arrow (=>) or reversible arrow (->)');

    Reaction.IsReversible := IsReversible;

    // Parse products - check if there are any products before parsing
    if not (Match(ttSemicolon) or IsAtEnd) and Match(ttIdentifier) then
    begin
      Products := ParseReactionParticipants;
      for I := 0 to High(Products) do
      begin
        // Ensure each product species exists in the model, respecting boundary status
        EnsureSpeciesExists(Products[I].SpeciesName, Products[I].IsBoundary);
        Reaction.Products.Add(Products[I]);
      end;
    end;
    // If no products (empty right side), Products array remains empty

    // Optional kinetic law
    if Match(ttSemicolon) then
    begin
      NextToken;
      if not (Match(ttSemicolon) or IsAtEnd) then
        Reaction.KineticLaw := ParseExpression;
    end;

    AModel.Reactions.Add(Reaction);
  except
    Reaction.Free;
    raise;
  end;
end;


procedure TAntimonyParser.ParseAssignment(AModel: TAntimonyModel);
var
  Assignment: TAntimonyAssignment;
  Variable: string;
begin
  if not Match(ttIdentifier) then
    Error('Expected variable name');

  Variable := CurrentToken.Value;
  NextToken;

  Consume(ttEquals, 'Expected "=" in assignment');

  Assignment := TAntimonyAssignment.Create(Variable, ParseExpression);
  AModel.Assignments.Add(Assignment);
end;

procedure TAntimonyParser.ParseAssignmentRule(AModel: TAntimonyModel);
var
  AssignmentRule: TAntimonyAssignmentRule;
  Variable: string;
begin
  if not Match(ttIdentifier) then
    Error('Expected variable name');

  Variable := CurrentToken.Value;
  NextToken;

  Consume(ttColonEquals, 'Expected ":=" in assignment rule');

  AssignmentRule := TAntimonyAssignmentRule.Create(Variable, ParseExpression);
  AModel.AssignmentRules.Add(AssignmentRule);
end;


// Updated ParseReactionParticipants method in uAntimonyParser.pas:
function TAntimonyParser.ParseReactionParticipants: TArray<TReactionParticipant>;
var
  Participants: TList<TReactionParticipant>;
  Participant: TReactionParticipant;
  Stoichiometry: Double;
  SpeciesName: string;
  IsBoundary: Boolean;
begin
  Participants := TList<TReactionParticipant>.Create;
  try
    repeat
      Stoichiometry := 1.0;
      IsBoundary := False;

      // Optional stoichiometry
      if Match(ttNumber) then
      begin
        Stoichiometry := StrToFloat(CurrentToken.Value);
        NextToken;

        // Optional '*' after stoichiometry
        if Match(ttAsterisk) then
          NextToken;
      end;

      // Check for boundary species marker ($)
      if Match(ttDollar) then
      begin
        IsBoundary := True;
        NextToken;
      end;

      // Species name
      if Match(ttIdentifier) then
      begin
        SpeciesName := CurrentToken.Value;
        NextToken;

        Participant := TReactionParticipant.Create(SpeciesName, Stoichiometry, IsBoundary);
        Participants.Add(Participant);
      end
      else
        Error('Expected species name');

      // Continue if there's a '+'
      if Match(ttPlus) then
        NextToken
      else
        Break;

    until False;

    Result := Participants.ToArray;
  finally
    Participants.Free;
  end;
end;



function TAntimonyParser.ParseNumber: Double;
begin
  if Match(ttNumber) then
  begin
    try
      Result := StrToFloat(CurrentToken.Value);
      NextToken;
    except
      Error('Invalid number format: ' + CurrentToken.Value);
      Result := 0.0;
    end;
  end
  else if Match(ttMinus) then
  begin
    NextToken;
    if Match(ttNumber) then
    begin
      try
        Result := -StrToFloat(CurrentToken.Value);
        NextToken;
      except
        Error('Invalid number format: -' + CurrentToken.Value);
        Result := 0.0;
      end;
    end
    else
    begin
      Error('Expected number after minus sign');
      Result := 0.0;
    end;
  end
  else
  begin
    Error('Expected number');
    Result := 0.0;
  end;
end;

function TAntimonyParser.ParseIdentifierList: TArray<string>;
var
  Identifiers: TStringList;
begin
  Identifiers := TStringList.Create;
  try
    repeat
      if Match(ttIdentifier) then
      begin
        Identifiers.Add(CurrentToken.Value);
        NextToken;
      end
      else
        Error('Expected identifier');

      if Match(ttComma) then
        NextToken
      else
        Break;

    until False;

    Result := Identifiers.ToStringArray;
  finally
    Identifiers.Free;
  end;
end;

end.
