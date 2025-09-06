unit uAntimonyExpressionParser;

interface

uses
  Classes, SysUtils, Math,
  Generics.Collections,
  uAntimonyTypes;

type
  // Expression node types for AST
  TExpressionNodeType = (
    entNumber,
    entIdentifier,
    entBinaryOp,
    entUnaryOp,
    entFunctionCall
  );

  // Operator types
  TOperatorType = (
    otAdd, otSubtract, otMultiply, otDivide, otPower,
    otLess, otLessEqual, otGreater, otGreaterEqual,
    otEqual, otNotEqual, otAnd, otOr, otNot
  );

  // Expression AST node
  TExpressionNode = class
  private
    FNodeType: TExpressionNodeType;
    FValue: string;
    FOperator: TOperatorType;
    FLeft: TExpressionNode;
    FRight: TExpressionNode;
    FFunctionName: string;
    FArguments: TObjectList<TExpressionNode>;
  public
    constructor Create(ANodeType: TExpressionNodeType);
    destructor Destroy; override;

    property NodeType: TExpressionNodeType read FNodeType;
    property Value: string read FValue write FValue;
    property Operator: TOperatorType read FOperator write FOperator;
    property Left: TExpressionNode read FLeft write FLeft;
    property Right: TExpressionNode read FRight write FRight;
    property FunctionName: string read FFunctionName write FFunctionName;
    property Arguments: TObjectList<TExpressionNode> read FArguments;

    function ToString: string; override;
  end;

  // Expression parser
  TAntimonyExpressionParser = class
  private
    FTokens: TArray<TToken>;
    FPosition: Integer;
    FCurrentToken: TToken;

    procedure NextToken;
    function CurrentToken: TToken;
    function PeekToken: TToken;
    function Match(ATokenType: TTokenType): Boolean;
    function IsAtEnd: Boolean;
    procedure Error(const AMessage: string);
    function Consume(ATokenType: TTokenType; const AErrorMsg: string = ''): TToken;

    // Expression parsing methods (recursive descent)
    function ParseExpression: TExpressionNode;
    function ParseLogicalOr: TExpressionNode;
    function ParseLogicalAnd: TExpressionNode;
    function ParseEquality: TExpressionNode;
    function ParseComparison: TExpressionNode;
    function ParseTerm: TExpressionNode;
    function ParseFactor: TExpressionNode;
    function ParsePower: TExpressionNode;
    function ParseUnary: TExpressionNode;
    function ParsePrimary: TExpressionNode;
    function ParseFunctionCall(const AFunctionName: string): TExpressionNode;

    function GetOperatorPrecedence(AOperator: TOperatorType): Integer;
    function TokenToOperator(AToken: TToken): TOperatorType;

  public
    constructor Create(const ATokens: TArray<TToken>; AStartPosition: Integer = 0);
    function Parse: TExpressionNode;
    function ParseToString: string;
    property Position: Integer read FPosition;
  end;

  // Exception for expression parsing errors
  EAntimonyExpressionError = class(Exception)
  private
    FLine: Integer;
    FColumn: Integer;
  public
    constructor Create(const AMessage: string; ALine, AColumn: Integer);
    property Line: Integer read FLine;
    property Column: Integer read FColumn;
  end;

implementation

// TExpressionNode implementation

constructor TExpressionNode.Create(ANodeType: TExpressionNodeType);
begin
  inherited Create;
  FNodeType := ANodeType;
  FArguments := TObjectList<TExpressionNode>.Create(True);
end;

destructor TExpressionNode.Destroy;
begin
  FLeft.Free;
  FRight.Free;
  FArguments.Free;
  inherited Destroy;
end;

// Helper function for OperatorToString (defined here to be accessible)
function OperatorToString(AOperator: TOperatorType): string;
begin
  case AOperator of
    otAdd: Result := '+';
    otSubtract: Result := '-';
    otMultiply: Result := '*';
    otDivide: Result := '/';
    otPower: Result := '^';
    otLess: Result := '<';
    otLessEqual: Result := '<=';
    otGreater: Result := '>';
    otGreaterEqual: Result := '>=';
    otEqual: Result := '==';
    otNotEqual: Result := '!=';
    otAnd: Result := '&&';
    otOr: Result := '||';
    otNot: Result := '!';
  else
    Result := '?';
  end;
end;


function TExpressionNode.ToString: string;
var
  I: Integer;
  Args: string;
begin
  case FNodeType of
    entNumber:
      Result := FValue;
    entIdentifier:
      Result := FValue;
    entBinaryOp:
      Result := Format('(%s %s %s)', [FLeft.ToString, OperatorToString(FOperator), FRight.ToString]);
    entUnaryOp:
      Result := Format('(%s%s)', [OperatorToString(FOperator), FRight.ToString]);
    entFunctionCall:
      begin
        Args := '';
        for I := 0 to FArguments.Count - 1 do
        begin
          if Args <> '' then
            Args := Args + ', ';
          Args := Args + FArguments[I].ToString;
        end;
        Result := Format('%s(%s)', [FFunctionName, Args]);
      end;
  else
    Result := 'Unknown';
  end;
end;

// TAntimonyExpressionParser implementation

constructor TAntimonyExpressionParser.Create(const ATokens: TArray<TToken>; AStartPosition: Integer);
begin
  inherited Create;
  FTokens := ATokens;
  FPosition := AStartPosition;
  if FPosition < Length(FTokens) then
    FCurrentToken := FTokens[FPosition];
end;

procedure TAntimonyExpressionParser.NextToken;
begin
  Inc(FPosition);
  if FPosition < Length(FTokens) then
    FCurrentToken := FTokens[FPosition];
end;

function TAntimonyExpressionParser.CurrentToken: TToken;
begin
  if FPosition < Length(FTokens) then
    Result := FTokens[FPosition]
  else
  begin
    Result.TokenType := ttEOF;
    Result.Value := '';
    Result.Line := 0;
    Result.Column := 0;
  end;
end;

function TAntimonyExpressionParser.PeekToken: TToken;
begin
  if FPosition + 1 < Length(FTokens) then
    Result := FTokens[FPosition + 1]
  else
  begin
    Result.TokenType := ttEOF;
    Result.Value := '';
    Result.Line := 0;
    Result.Column := 0;
  end;
end;

function TAntimonyExpressionParser.Match(ATokenType: TTokenType): Boolean;
begin
  Result := CurrentToken.TokenType = ATokenType;
end;

function TAntimonyExpressionParser.IsAtEnd: Boolean;
begin
  Result := Match(ttEOF) or Match(ttSemicolon);
end;

procedure TAntimonyExpressionParser.Error(const AMessage: string);
begin
  raise EAntimonyExpressionError.Create(AMessage, CurrentToken.Line, CurrentToken.Column);
end;

function TAntimonyExpressionParser.Consume(ATokenType: TTokenType; const AErrorMsg: string): TToken;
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
      Error(Format('Expected token type, got %s', [CurrentToken.Value]));
    Result := CurrentToken;
  end;
end;

function TAntimonyExpressionParser.Parse: TExpressionNode;
begin
  Result := ParseExpression;
end;

function TAntimonyExpressionParser.ParseToString: string;
var
  Node: TExpressionNode;
begin
  Node := Parse;
  try
    Result := Node.ToString;
  finally
    Node.Free;
  end;
end;

function TAntimonyExpressionParser.ParseExpression: TExpressionNode;
begin
  Result := ParseLogicalOr;
end;

function TAntimonyExpressionParser.ParseLogicalOr: TExpressionNode;
var
  Node: TExpressionNode;
  Op: TOperatorType;
begin
  Result := ParseLogicalAnd;

  while CurrentToken.Value = '||' do
  begin
    Op := otOr;
    NextToken;
    Node := TExpressionNode.Create(entBinaryOp);
    Node.Operator := Op;
    Node.Left := Result;
    Node.Right := ParseLogicalAnd;
    Result := Node;
  end;
end;

function TAntimonyExpressionParser.ParseLogicalAnd: TExpressionNode;
var
  Node: TExpressionNode;
  Op: TOperatorType;
begin
  Result := ParseEquality;

  while CurrentToken.Value = '&&' do
  begin
    Op := otAnd;
    NextToken;
    Node := TExpressionNode.Create(entBinaryOp);
    Node.Operator := Op;
    Node.Left := Result;
    Node.Right := ParseEquality;
    Result := Node;
  end;
end;

function TAntimonyExpressionParser.ParseEquality: TExpressionNode;
var
  Node: TExpressionNode;
  Op: TOperatorType;
begin
  Result := ParseComparison;

  while (CurrentToken.Value = '==') or (CurrentToken.Value = '!=') do
  begin
    if CurrentToken.Value = '==' then
      Op := otEqual
    else
      Op := otNotEqual;
    NextToken;
    Node := TExpressionNode.Create(entBinaryOp);
    Node.Operator := Op;
    Node.Left := Result;
    Node.Right := ParseComparison;
    Result := Node;
  end;
end;

function TAntimonyExpressionParser.ParseComparison: TExpressionNode;
var
  Node: TExpressionNode;
  Op: TOperatorType;
begin
  Result := ParseTerm;

  while (CurrentToken.Value = '<') or (CurrentToken.Value = '<=') or
        (CurrentToken.Value = '>') or (CurrentToken.Value = '>=') do
  begin
    if CurrentToken.Value = '<' then
      Op := otLess
    else if CurrentToken.Value = '<=' then
      Op := otLessEqual
    else if CurrentToken.Value = '>' then
      Op := otGreater
    else
      Op := otGreaterEqual;
    NextToken;
    Node := TExpressionNode.Create(entBinaryOp);
    Node.Operator := Op;
    Node.Left := Result;
    Node.Right := ParseTerm;
    Result := Node;
  end;
end;

function TAntimonyExpressionParser.ParseTerm: TExpressionNode;
var
  Node: TExpressionNode;
  Op: TOperatorType;
begin
  Result := ParseFactor;

  while Match(ttPlus) or Match(ttMinus) do
  begin
    if Match(ttPlus) then
      Op := otAdd
    else
      Op := otSubtract;
    NextToken;
    Node := TExpressionNode.Create(entBinaryOp);
    Node.Operator := Op;
    Node.Left := Result;
    Node.Right := ParseFactor;
    Result := Node;
  end;
end;

function TAntimonyExpressionParser.ParseFactor: TExpressionNode;
var
  Node: TExpressionNode;
  Op: TOperatorType;
begin
  Result := ParsePower;

  while Match(ttAsterisk) or (CurrentToken.Value = '/') do
  begin
    if Match(ttAsterisk) then
      Op := otMultiply
    else
      Op := otDivide;
    NextToken;
    Node := TExpressionNode.Create(entBinaryOp);
    Node.Operator := Op;
    Node.Left := Result;
    Node.Right := ParsePower;
    Result := Node;
  end;
end;

function TAntimonyExpressionParser.ParsePower: TExpressionNode;
var
  Node: TExpressionNode;
begin
  Result := ParseUnary;

  // Right associative
  if CurrentToken.Value = '^' then
  begin
    NextToken;
    Node := TExpressionNode.Create(entBinaryOp);
    Node.Operator := otPower;
    Node.Left := Result;
    Node.Right := ParsePower; // Right associative recursion
    Result := Node;
  end;
end;

function TAntimonyExpressionParser.ParseUnary: TExpressionNode;
var
  Op: TOperatorType;
begin
  if Match(ttMinus) or (CurrentToken.Value = '!') then
  begin
    if Match(ttMinus) then
      Op := otSubtract
    else
      Op := otNot;
    NextToken;
    Result := TExpressionNode.Create(entUnaryOp);
    Result.Operator := Op;
    Result.Right := ParseUnary;
  end
  else
    Result := ParsePrimary;
end;

function TAntimonyExpressionParser.ParsePrimary: TExpressionNode;
var
  FuncName: string;
begin
  if Match(ttNumber) then
  begin
    Result := TExpressionNode.Create(entNumber);
    Result.Value := CurrentToken.Value;
    NextToken;
  end
  else if Match(ttIdentifier) then
  begin
    FuncName := CurrentToken.Value;
    NextToken;

    // Check if this is a function call
    if Match(ttLeftParen) then
      Result := ParseFunctionCall(FuncName)
    else
    begin
      // Just an identifier
      Result := TExpressionNode.Create(entIdentifier);
      Result.Value := FuncName;
    end;
  end
  else if Match(ttLeftParen) then
  begin
    NextToken; // consume '('
    Result := ParseExpression;
    Consume(ttRightParen, 'Expected ")" after expression');
  end
  else
  begin
    Error('Expected number, identifier, or "("');
    Result := nil; // This won't be reached due to Error raising exception
  end;
end;

function TAntimonyExpressionParser.ParseFunctionCall(const AFunctionName: string): TExpressionNode;
begin
  Result := TExpressionNode.Create(entFunctionCall);
  Result.FunctionName := AFunctionName;

  Consume(ttLeftParen, 'Expected "(" after function name');

  // Parse arguments
  if not Match(ttRightParen) then
  begin
    repeat
      Result.Arguments.Add(ParseExpression);
      if Match(ttComma) then
        NextToken
      else
        Break;
    until False;
  end;

  Consume(ttRightParen, 'Expected ")" after function arguments');
end;

function TAntimonyExpressionParser.GetOperatorPrecedence(AOperator: TOperatorType): Integer;
begin
  case AOperator of
    otOr: Result := 1;
    otAnd: Result := 2;
    otEqual, otNotEqual: Result := 3;
    otLess, otLessEqual, otGreater, otGreaterEqual: Result := 4;
    otAdd, otSubtract: Result := 5;
    otMultiply, otDivide: Result := 6;
    otPower: Result := 7;
    otNot: Result := 8; // Unary operators have high precedence
  else
    Result := 0;
  end;
end;

function TAntimonyExpressionParser.TokenToOperator(AToken: TToken): TOperatorType;
begin
  case AToken.TokenType of
    ttPlus: Result := otAdd;
    ttMinus: Result := otSubtract;
    ttAsterisk: Result := otMultiply;
  else
    if AToken.Value = '/' then Result := otDivide
    else if AToken.Value = '^' then Result := otPower
    else if AToken.Value = '<' then Result := otLess
    else if AToken.Value = '<=' then Result := otLessEqual
    else if AToken.Value = '>' then Result := otGreater
    else if AToken.Value = '>=' then Result := otGreaterEqual
    else if AToken.Value = '==' then Result := otEqual
    else if AToken.Value = '!=' then Result := otNotEqual
    else if AToken.Value = '&&' then Result := otAnd
    else if AToken.Value = '||' then Result := otOr
    else if AToken.Value = '!' then Result := otNot
    else Result := otAdd; // Default fallback
  end;
end;

// EAntimonyExpressionError implementation

constructor EAntimonyExpressionError.Create(const AMessage: string; ALine, AColumn: Integer);
begin
  inherited Create(Format('%s at line %d, column %d', [AMessage, ALine, AColumn]));
  FLine := ALine;
  FColumn := AColumn;
end;

end.
