unit uAntimonyTypes;

interface

uses
  Classes, SysUtils, Generics.Collections;

type
  // Token types for lexical analysis
  TTokenType = (
    ttIdentifier,     // Variable/species names
    ttNumber,         // Numeric values
    ttString,         // String literals
    ttArrow,          // -> (irreversible reaction arrow)
    ttBiArrow,        // <-> (reversible reaction)
    ttSemicolon,      // ; (statement separator)
    ttColon,          // : (assignment)
    ttColonEquals,    // := (assignment rule)
    ttComma,          // , (parameter separator)
    ttPlus,           // + (reactant/product separator)
    ttMinus,          // - (minus sign)
    ttAsterisk,       // * (stoichiometry)
    ttLeftParen,      // ( (left parenthesis)
    ttRightParen,     // ) (right parenthesis)
    ttEquals,         // = (assignment)
    ttDollar,         // $ (boundary species)
    ttKeyword,        // Reserved keywords
    ttEOF,            // End of file
    ttUnknown         // Unknown token
  );

  // Antimony keywords
  TAntimonyKeyword = (
    kwFunction,
    kwModel,
    kwEnd,
    kwCompartment,
    kwSpecies,
    kwReaction,
    kwAt,
    kwIn,
    kwIs,
    kwVar,
    kwConst,
    kwUnit
  );

  // Token record
  TToken = record
    TokenType: TTokenType;
    Value: string;
    Line: Integer;
    Column: Integer;
    Keyword: TAntimonyKeyword;
  end;

  // Species definition
  TAntimonySpecies = class
  private
    FId: string;
    FCompartment: string;
    FInitialValue: Double;
    FIsBoundary: Boolean;
    FIsConstant: Boolean;
  public
    constructor Create(const AId: string);
    property Id: string read FId write FId;
    property Compartment: string read FCompartment write FCompartment;
    property InitialValue: Double read FInitialValue write FInitialValue;
    property IsBoundary: Boolean read FIsBoundary write FIsBoundary;
    property IsConstant: Boolean read FIsConstant write FIsConstant;
  end;

  // Parameter definition
  TAntimonyParameter = class
  private
    FId: string;
    FValue: Double;
    FIsConstant: Boolean;
  public
    constructor Create(const Aid: string; AValue: Double);
    property id: string read FId write FId;
    property Value: Double read FValue write FValue;
    property IsConstant: Boolean read FIsConstant write FIsConstant;
  end;

  // Compartment definition
  TAntimonyCompartment = class
  private
    FId: string;
    FSize: Double;
    FDimensions: Integer;
  public
    constructor Create(const AId: string);
    property Id: string read FId write FId;
    property Size: Double read FSize write FSize;
    property Dimensions: Integer read FDimensions write FDimensions;
  end;

  // Reaction participant (reactant or product)
  TReactionParticipant = class
  private
    FSpeciesName: string;
    FStoichiometry: Double;
    FIsBoundary: Boolean;  // Add this field
  public
    constructor Create(const ASpeciesName: string; AStoichiometry: Double = 1.0; AIsBoundary: Boolean = False);
    property SpeciesName: string read FSpeciesName write FSpeciesName;
    property Stoichiometry: Double read FStoichiometry write FStoichiometry;
    property IsBoundary: Boolean read FIsBoundary write FIsBoundary;  // Add this property
  end;

  // Reaction definition
  TAntimonyReaction = class
  private
    FId: string;
    FReactants: TObjectList<TReactionParticipant>;
    FProducts: TObjectList<TReactionParticipant>;
    FIsReversible: Boolean;
    FKineticLaw: string;
  public
    constructor Create(const AId: string);
    destructor Destroy; override;
    property Id: string read FId write FId;
    property Reactants: TObjectList<TReactionParticipant> read FReactants;
    property Products: TObjectList<TReactionParticipant> read FProducts;
    property IsReversible: Boolean read FIsReversible write FIsReversible;
    property KineticLaw: string read FKineticLaw write FKineticLaw;
  end;

  // Assignment (simple assignment with =)
  TAntimonyAssignment = class
  private
    FVariable: string;
    FExpression: string;
  public
    constructor Create(const AVariable, AExpression: string);
    property Variable: string read FVariable write FVariable;
    property Expression: string read FExpression write FExpression;
  end;

  // Assignment rule (rate rule with :=)
  TAntimonyAssignmentRule = class
  private
    FVariable: string;
    FExpression: string;
  public
    constructor Create(const AVariable, AExpression: string);
    property Variable: string read FVariable write FVariable;
    property Expression: string read FExpression write FExpression;
  end;

  TListOfAssignments = class (TObjectList<TAntimonyAssignment>)
        function FindAssignment (Variablename : string) : integer;
  end;

  // Model definition
  TAntimonyModel = class
  private
    FName: string;
    FSpecies: TObjectList<TAntimonySpecies>;
    FParameters: TObjectList<TAntimonyParameter>;
    FCompartments: TObjectList<TAntimonyCompartment>;
    FReactions: TObjectList<TAntimonyReaction>;
    FAssignments: TListOfAssignments;
    FAssignmentRules: TObjectList<TAntimonyAssignmentRule>;
  public
    constructor Create(const AName: string = '');
    destructor Destroy; override;
    function FindSpecies (Id : string) : integer;
    property Name: string read FName write FName;
    property Species: TObjectList<TAntimonySpecies> read FSpecies;
    property Compartments: TObjectList<TAntimonyCompartment> read FCompartments;
    property Reactions: TObjectList<TAntimonyReaction> read FReactions;
    property Assignments: TListOfAssignments read FAssignments;
    property AssignmentRules: TObjectList<TAntimonyAssignmentRule> read FAssignmentRules;
  end;

  // Exception class for parser errors
  EAntimonyParserError = class(Exception)
  private
    FLine: Integer;
    FColumn: Integer;
  public
    constructor Create(const AMessage: string; ALine, AColumn: Integer);
    property Line: Integer read FLine;
    property Column: Integer read FColumn;
  end;

implementation

// TAntimonySpecies implementation

constructor TAntimonySpecies.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
  FCompartment := '';
  FInitialValue := 0.0;
  FIsBoundary := False;
  FIsConstant := False;
end;

// TAntimonyParameter implementation

constructor TAntimonyParameter.Create(const AId: string; AValue: Double);
begin
  inherited Create;
  FId := Aid;
  FValue := AValue;
  FIsConstant := True;
end;

// TAntimonyCompartment implementation

constructor TAntimonyCompartment.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
  FSize := 1.0;
  FDimensions := 3;
end;

// TReactionParticipant implementation

constructor TReactionParticipant.Create(const ASpeciesName: string; AStoichiometry: Double; AIsBoundary: Boolean);
begin
  inherited Create;
  FSpeciesName := ASpeciesName;
  FStoichiometry := AStoichiometry;
  FIsBoundary := AIsBoundary;
end;

// TAntimonyReaction implementation

constructor TAntimonyReaction.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
  FReactants := TObjectList<TReactionParticipant>.Create(True);
  FProducts := TObjectList<TReactionParticipant>.Create(True);
  FIsReversible := False;
  FKineticLaw := '';
end;

destructor TAntimonyReaction.Destroy;
begin
  FReactants.Free;
  FProducts.Free;
  inherited Destroy;
end;

// TAntimonyAssignment implementation

constructor TAntimonyAssignment.Create(const AVariable, AExpression: string);
begin
  inherited Create;
  FVariable := AVariable;
  FExpression := AExpression;
end;

// TAntimonyAssignmentRule implementation

constructor TAntimonyAssignmentRule.Create(const AVariable, AExpression: string);
begin
  inherited Create;
  FVariable := AVariable;
  FExpression := AExpression;
end;

// -----------------------------------------------------------

function TListOfAssignments.FindAssignment (VariableName : string) : integer;
var i : integer;
begin
  result := -1;
  for i := 0 to Count - 1 do
      begin
      if VariableName = Items[i].FVariable then
         exit (i);
      end;
end;

// TAntimonyModel implementation

constructor TAntimonyModel.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
  FSpecies := TObjectList<TAntimonySpecies>.Create(True);
  FParameters := TObjectList<TAntimonyParameter>.Create(True);
  FCompartments := TObjectList<TAntimonyCompartment>.Create(True);
  FReactions := TObjectList<TAntimonyReaction>.Create(True);
  FAssignments := TListOfAssignments.Create(True);
  FAssignmentRules := TObjectList<TAntimonyAssignmentRule>.Create(True);
end;

destructor TAntimonyModel.Destroy;
begin
  FSpecies.Free;
  FParameters.Free;
  FCompartments.Free;
  FReactions.Free;
  FAssignments.Free;
  FAssignmentRules.Free;
  inherited Destroy;
end;


function TAntimonyModel.FindSpecies (Id : string) : integer;
var i : integer;
begin
  result := -1;
  for i := 0 to Species.Count - 1 do
     if Id = Species[i].FId then
        exit (i);
end;


// EAntimonyParserError implementation

constructor EAntimonyParserError.Create(const AMessage: string; ALine, AColumn: Integer);
begin
  inherited Create(Format('%s at line %d, column %d', [AMessage, ALine, AColumn]));
  FLine := ALine;
  FColumn := AColumn;
end;

end.
