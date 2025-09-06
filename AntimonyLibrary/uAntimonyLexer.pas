unit uAntimonyLexer;

interface

uses
  Classes, SysUtils,
  Generics.Collections,
  uAntimonyTypes;

type
  // Lexical analyzer for Antimony language
  TAntimonyLexer = class
  private
    FSource: string;
    FPosition: Integer;
    FLine: Integer;
    FColumn: Integer;
    FCurrentChar: Char;

    procedure NextChar;
    procedure SkipWhitespace;
    procedure SkipComment;
    function ReadString: string;
    function ReadNumber: string;
    function ReadIdentifier: string;
    function IsAlpha(C: Char): Boolean;
    function IsAlphaNum(C: Char): Boolean;
    function IsDigit(C: Char): Boolean;
    function IsWhitespace(C: Char): Boolean;
    function CurrentChar: Char;
    function PeekChar: Char;
  public
    constructor Create(const ASource: string);
    function NextToken: TToken;
    function Tokenize: TArray<TToken>;
    property Line: Integer read FLine;
    property Column: Integer read FColumn;
  end;

implementation

const
  AntimonyKeywords: array[TAntimonyKeyword] of string = (
    'function', 'model', 'end', 'compartment', 'species',
    'reaction', 'at', 'in', 'is', 'var', 'const', 'unit'
  );

function IsAntimonyKeyword(const AWord: string; out AKeyword: TAntimonyKeyword): Boolean;
var
  I: TAntimonyKeyword;
begin
  Result := False;
  for I := Low(TAntimonyKeyword) to High(TAntimonyKeyword) do
  begin
    if SameText(AWord, AntimonyKeywords[I]) then
    begin
      AKeyword := I;
      Result := True;
      Break;
    end;
  end;
end;

constructor TAntimonyLexer.Create(const ASource: string);
begin
  inherited Create;
  FSource := ASource;
  FPosition := 1;
  FLine := 1;
  FColumn := 1;
  if Length(FSource) > 0 then
    FCurrentChar := FSource[1]
  else
    FCurrentChar := #0;
end;

procedure TAntimonyLexer.NextChar;
begin
if FPosition <= Length(FSource) then
   begin
   if FCurrentChar = #10 then
      begin
      Inc(FLine);
      FColumn := 1;
      end
    else
      Inc(FColumn);

   Inc(FPosition);
   if FPosition <= Length(FSource) then
      FCurrentChar := FSource[FPosition]
   else
      FCurrentChar := #0;
   end;
end;

function TAntimonyLexer.CurrentChar: Char;
begin
  Result := FCurrentChar;
end;

function TAntimonyLexer.PeekChar: Char;
begin
  if FPosition + 1 <= Length(FSource) then
    Result := FSource[FPosition + 1]
  else
    Result := #0;
end;

function TAntimonyLexer.IsAlpha(C: Char): Boolean;
begin
  Result := C in ['a'..'z', 'A'..'Z', '_'];
end;

function TAntimonyLexer.IsAlphaNum(C: Char): Boolean;
begin
  Result := C in ['a'..'z', 'A'..'Z', '0'..'9', '_'];
end;

function TAntimonyLexer.IsDigit(C: Char): Boolean;
begin
  Result := C in ['0'..'9'];
end;

function TAntimonyLexer.IsWhitespace(C: Char): Boolean;
begin
  Result := C in [' ', #9, #10, #13];
end;

procedure TAntimonyLexer.SkipWhitespace;
begin
  while IsWhitespace(CurrentChar) do
    NextChar;
end;

procedure TAntimonyLexer.SkipComment;
begin
  if CurrentChar = '/' then
  begin
    if PeekChar = '/' then
    begin
      // Single line comment
      NextChar; // skip first /
      NextChar; // skip second /
      while (CurrentChar <> #10) and (CurrentChar <> #0) do
        NextChar;
    end
    else if PeekChar = '*' then
    begin
      // Multi-line comment
      NextChar; // skip /
      NextChar; // skip *
      while CurrentChar <> #0 do
      begin
        if (CurrentChar = '*') and (PeekChar = '/') then
        begin
          NextChar; // skip *
          NextChar; // skip /
          Break;
        end;
        NextChar;
      end;
    end;
  end
  else if CurrentChar = '#' then
  begin
    // Single line comment (alternative syntax)
    while (CurrentChar <> #10) and (CurrentChar <> #0) do
      NextChar;
  end;
end;

function TAntimonyLexer.ReadString: string;
var
  Quote: Char;
begin
  Result := '';
  Quote := CurrentChar; // " or '
  NextChar; // skip opening quote

  while (CurrentChar <> Quote) and (CurrentChar <> #0) do
  begin
    if CurrentChar = '\' then
    begin
      NextChar;
      case CurrentChar of
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'r': Result := Result + #13;
        '\': Result := Result + '\';
        '"': Result := Result + '"';
        '''': Result := Result + '''';
      else
        Result := Result + CurrentChar;
      end;
    end
    else
      Result := Result + CurrentChar;
    NextChar;
  end;

  if CurrentChar = Quote then
    NextChar; // skip closing quote
end;

function TAntimonyLexer.ReadNumber: string;
var
  HasDot: Boolean;
begin
  Result := '';
  HasDot := False;

  while IsDigit(CurrentChar) or ((CurrentChar = '.') and not HasDot) do
  begin
    if CurrentChar = '.' then
      HasDot := True;
    Result := Result + CurrentChar;
    NextChar;
  end;

  // Scientific notation
  if CurrentChar in ['e', 'E'] then
  begin
    Result := Result + CurrentChar;
    NextChar;
    if CurrentChar in ['+', '-'] then
    begin
      Result := Result + CurrentChar;
      NextChar;
    end;
    while IsDigit(CurrentChar) do
    begin
      Result := Result + CurrentChar;
      NextChar;
    end;
  end;
end;

function TAntimonyLexer.ReadIdentifier: string;
begin
  Result := '';
  while IsAlphaNum(CurrentChar) do
  begin
    Result := Result + CurrentChar;
    NextChar;
  end;
end;

function TAntimonyLexer.NextToken: TToken;
var
  Keyword: TAntimonyKeyword;
begin
  // Skip whitespace and comments
  repeat
    SkipWhitespace;
    if (CurrentChar = '/') or (CurrentChar = '#') then
      SkipComment
    else
      Break;
  until False;

  Result.Line := FLine;
  Result.Column := FColumn;
  Result.Keyword := kwFunction; // default value

  case CurrentChar of
    #0:
      begin
        Result.TokenType := ttEOF;
        Result.Value := '';
      end;
    '"', '''':
      begin
        Result.TokenType := ttString;
        Result.Value := ReadString;
      end;
    '0'..'9':
      begin
        Result.TokenType := ttNumber;
        Result.Value := ReadNumber;
      end;
    'a'..'z', 'A'..'Z', '_':
      begin
        Result.Value := ReadIdentifier;
        if IsAntimonyKeyword(Result.Value, Keyword) then
        begin
          Result.TokenType := ttKeyword;
          Result.Keyword := Keyword;
        end
        else
          Result.TokenType := ttIdentifier;
      end;
    '-':
      begin
        if PeekChar = '>' then
        begin
          Result.TokenType := ttArrow;
          Result.Value := '->';
          NextChar;
          NextChar;
        end
        else
        begin
          Result.TokenType := ttMinus;
          Result.Value := '-';
          NextChar;
        end;
      end;
    '<':
      begin
        if PeekChar = '-' then
        begin
          NextChar; // skip <
          if PeekChar = '>' then
          begin
            Result.TokenType := ttBiArrow;
            Result.Value := '<->';  // Reversible arrow
            NextChar; // skip -
            NextChar; // skip >
          end
          else
          begin
            Result.TokenType := ttUnknown;
            Result.Value := '<';
            NextChar;
          end;
        end
        else
        begin
          Result.TokenType := ttUnknown;
          Result.Value := '<';
          NextChar;
        end;
      end;
    ';':
      begin
        Result.TokenType := ttSemicolon;
        Result.Value := ';';
        NextChar;
      end;
    ':':
      begin
        if PeekChar = '=' then
        begin
          Result.TokenType := ttColonEquals;
          Result.Value := ':=';
          NextChar; // skip :
          NextChar; // skip =
        end
        else
        begin
          Result.TokenType := ttColon;
          Result.Value := ':';
          NextChar;
        end;
      end;
    ',':
      begin
        Result.TokenType := ttComma;
        Result.Value := ',';
        NextChar;
      end;
    '+':
      begin
        Result.TokenType := ttPlus;
        Result.Value := '+';
        NextChar;
      end;
    '*':
      begin
        Result.TokenType := ttAsterisk;
        Result.Value := '*';
        NextChar;
      end;
    '(':
      begin
        Result.TokenType := ttLeftParen;
        Result.Value := '(';
        NextChar;
      end;
    ')':
      begin
        Result.TokenType := ttRightParen;
        Result.Value := ')';
        NextChar;
      end;
    '=':
      begin
        Result.TokenType := ttEquals;
        Result.Value := '=';
        NextChar;
      end;
    '$':
      begin
        Result.TokenType := ttDollar;
        Result.Value := '$';
        NextChar;
      end;
  else
    Result.TokenType := ttUnknown;
    Result.Value := CurrentChar;
    NextChar;
  end;
end;

function TAntimonyLexer.Tokenize: TArray<TToken>;
var
  TokenList: TList<TToken>;
  Token: TToken;
begin
  TokenList := TList<TToken>.Create;
  try
    repeat
      Token := NextToken;
      TokenList.Add(Token);
    until Token.TokenType = ttEOF;

    Result := TokenList.ToArray;
  finally
    TokenList.Free;
  end;
end;

end.
