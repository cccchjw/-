%{
/* syntax.y - SysY语法分析器 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include "syntax.h"

/* 外部声明 */
extern int yylex(void);
extern int yylineno;
extern char *yytext;
extern FILE *yyin;

/* 全局变量 */
int error_count = 0;
TreeNode *syntax_tree = NULL;

/* 错误处理函数 */
void yyerror(const char *msg);

/* 创建语法单元节点 */
TreeNode *create_syntax_node(const char *name, int lineno, int child_count, ...) {
    TreeNode *node = (TreeNode *)malloc(sizeof(TreeNode));
    node->type = NODE_SYNTAX;
    node->name = strdup(name);
    node->lineno = lineno;
    node->value = NULL;
    node->is_empty = (child_count == 0);
    node->child = NULL;
    node->sibling = NULL;
    
    if (child_count > 0) {
        va_list args;
        va_start(args, child_count);
        
        TreeNode *first_child = va_arg(args, TreeNode *);
        node->child = first_child;
        if (first_child) {
            node->lineno = first_child->lineno;
        }
        
        TreeNode *prev = first_child;
        for (int i = 1; i < child_count; i++) {
            TreeNode *child = va_arg(args, TreeNode *);
            if (prev && child) {
                prev->sibling = child;
            }
            if (child) {
                prev = child;
            }
        }
        
        va_end(args);
    }
    
    return node;
}

/* 创建词法单元节点 */
TreeNode *create_token_node(const char *name, int lineno, const char *value) {
    TreeNode *node = (TreeNode *)malloc(sizeof(TreeNode));
    node->type = NODE_TOKEN;
    node->name = strdup(name);
    node->lineno = lineno;
    node->value = value ? strdup(value) : NULL;
    node->is_empty = 0;
    node->child = NULL;
    node->sibling = NULL;
    return node;
}

/* 打印语法树 */
void print_tree(TreeNode *node, int depth) {
    if (node == NULL) return;
    
    /* 打印缩进 */
    for (int i = 0; i < depth; i++) {
        printf("  ");
    }
    
    if (node->type == NODE_SYNTAX) {
        /* 语法单元 */
        if (node->is_empty) {
            /* 产生ε的语法单元只打印名称 */
            printf("%s\n", node->name);
        } else {
            /* 普通语法单元打印名称和行号 */
            printf("%s (%d)\n", node->name, node->lineno);
        }
    } else {
        /* 词法单元 */
        if (node->value) {
            printf("%s: %s\n", node->name, node->value);
        } else {
            printf("%s\n", node->name);
        }
    }
    
    /* 递归打印子节点 */
    print_tree(node->child, depth + 1);
    
    /* 打印兄弟节点 */
    print_tree(node->sibling, depth);
}

/* 释放语法树 */
void free_tree(TreeNode *node) {
    if (node == NULL) return;
    
    free_tree(node->child);
    free_tree(node->sibling);
    
    if (node->name) free(node->name);
    if (node->value) free(node->value);
    free(node);
}

/* 八进制转十进制 */
int convert_octal(char *str) {
    int result = 0;
    int i = (str[0] == '0') ? 1 : 0;
    for (; str[i] != '\0'; i++) {
        result = result * 8 + (str[i] - '0');
    }
    return result;
}

/* 十六进制转十进制 */
int convert_hex(char *str) {
    int result = 0;
    int i = 2;  /* 跳过0x */
    for (; str[i] != '\0'; i++) {
        char c = str[i];
        if (c >= '0' && c <= '9') {
            result = result * 16 + (c - '0');
        } else if (c >= 'a' && c <= 'f') {
            result = result * 16 + (c - 'a' + 10);
        } else if (c >= 'A' && c <= 'F') {
            result = result * 16 + (c - 'A' + 10);
        }
    }
    return result;
}

%}

/* 定义语义值类型 */
%union {
    TreeNode *node;
    int intval;
    char *strval;
}

/* 词法单元声明 */
%token <node> INTTK FLOATTK VOIDTK CONSTTK
%token <node> IFTK ELSETK WHILETK BREAKTK CONTINUETK RETURNTK
%token <node> INTCON FLOATCON
%token <node> ID
%token <node> PLUS MINU MULT DIV MOD
%token <node> EQL NEQ LSS GRE LEQ GEQ
%token <node> AND OR NOT
%token <node> ASSIGN
%token <node> COMMA SEMICN
%token <node> LPARENT RPARENT LBRACE RBRACE LBRACK RBRACK

/* 语法单元类型 */
%type <node> CompUnit Decl ConstDecl ConstDef ConstInitVal
%type <node> VarDecl VarDef InitVal
%type <node> FuncDef FuncType FuncFParams FuncFParam
%type <node> Block BlockItem Stmt
%type <node> Exp Cond LVal PrimaryExp Number UnaryExp UnaryOp
%type <node> FuncRParams MulExp AddExp RelExp EqExp LAndExp LOrExp ConstExp
%type <node> BType ConstDefList VarDefList ExpList BlockItemList
%type <node> ArrayDimList ConstInitValList InitValList

/* 优先级和结合性 */
%right ASSIGN
%left OR
%left AND
%left EQL NEQ
%left LSS GRE LEQ GEQ
%left PLUS MINU
%left MULT DIV MOD
%right NOT

/* 处理悬挂else问题 */
%nonassoc LOWER_THAN_ELSE
%nonassoc ELSETK

%start CompUnit

%%

/* 编译单元 */
CompUnit
    : Decl {
        $$ = create_syntax_node("CompUnit", @$.first_line, 1, $1);
        syntax_tree = $$;
    }
    | FuncDef {
        $$ = create_syntax_node("CompUnit", @$.first_line, 1, $1);
        syntax_tree = $$;
    }
    | CompUnit Decl {
        $$ = create_syntax_node("CompUnit", @$.first_line, 2, $1, $2);
        syntax_tree = $$;
    }
    | CompUnit FuncDef {
        $$ = create_syntax_node("CompUnit", @$.first_line, 2, $1, $2);
        syntax_tree = $$;
    }
    ;

/* 声明 */
Decl
    : ConstDecl { $$ = create_syntax_node("Decl", @$.first_line, 1, $1); }
    | VarDecl { $$ = create_syntax_node("Decl", @$.first_line, 1, $1); }
    ;

/* 常量声明 */
ConstDecl
    : CONSTTK BType ConstDefList SEMICN {
        $$ = create_syntax_node("ConstDecl", @$.first_line, 4, $1, $2, $3, $4);
    }
    ;

ConstDefList
    : ConstDef { $$ = $1; }
    | ConstDefList COMMA ConstDef {
        $$ = create_syntax_node("ConstDefList", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 基本类型 */
BType
    : INTTK { $$ = create_syntax_node("BType", @$.first_line, 1, $1); }
    | FLOATTK { $$ = create_syntax_node("BType", @$.first_line, 1, $1); }
    ;

/* 常量定义 */
ConstDef
    : ID ASSIGN ConstInitVal {
        $$ = create_syntax_node("ConstDef", @$.first_line, 3, $1, $2, $3);
    }
    | ID ArrayDimList ASSIGN ConstInitVal {
        $$ = create_syntax_node("ConstDef", @$.first_line, 4, $1, $2, $3, $4);
    }
    ;

ArrayDimList
    : LBRACK ConstExp RBRACK {
        $$ = create_syntax_node("ArrayDimList", @$.first_line, 3, $1, $2, $3);
    }
    | ArrayDimList LBRACK ConstExp RBRACK {
        $$ = create_syntax_node("ArrayDimList", @$.first_line, 4, $1, $2, $3, $4);
    }
    ;

/* 常量初值 */
ConstInitVal
    : ConstExp { $$ = create_syntax_node("ConstInitVal", @$.first_line, 1, $1); }
    | LBRACE RBRACE {
        $$ = create_syntax_node("ConstInitVal", @$.first_line, 2, $1, $2);
    }
    | LBRACE ConstInitVal ConstInitValList RBRACE {
        $$ = create_syntax_node("ConstInitVal", @$.first_line, 4, $1, $2, $3, $4);
    }
    ;

ConstInitValList
    : /* empty */ { $$ = NULL; }
    | ConstInitValList COMMA ConstInitVal {
        $$ = create_syntax_node("ConstInitValList", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 变量声明 */
VarDecl
    : BType VarDefList SEMICN {
        $$ = create_syntax_node("VarDecl", @$.first_line, 3, $1, $2, $3);
    }
    ;

VarDefList
    : VarDef { $$ = $1; }
    | VarDefList COMMA VarDef {
        $$ = create_syntax_node("VarDefList", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 变量定义 */
VarDef
    : ID { $$ = create_syntax_node("VarDef", @$.first_line, 1, $1); }
    | ID ArrayDimList {
        $$ = create_syntax_node("VarDef", @$.first_line, 2, $1, $2);
    }
    | ID ASSIGN InitVal {
        $$ = create_syntax_node("VarDef", @$.first_line, 3, $1, $2, $3);
    }
    | ID ArrayDimList ASSIGN InitVal {
        $$ = create_syntax_node("VarDef", @$.first_line, 4, $1, $2, $3, $4);
    }
    ;

/* 变量初值 */
InitVal
    : Exp { $$ = create_syntax_node("InitVal", @$.first_line, 1, $1); }
    | LBRACE RBRACE {
        $$ = create_syntax_node("InitVal", @$.first_line, 2, $1, $2);
    }
    | LBRACE InitVal InitValList RBRACE {
        $$ = create_syntax_node("InitVal", @$.first_line, 4, $1, $2, $3, $4);
    }
    ;

InitValList
    : /* empty */ { $$ = NULL; }
    | InitValList COMMA InitVal {
        $$ = create_syntax_node("InitValList", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 函数定义 */
FuncDef
    : FuncType ID LPARENT RPARENT Block {
        $$ = create_syntax_node("FuncDef", @$.first_line, 5, $1, $2, $3, $4, $5);
    }
    | FuncType ID LPARENT FuncFParams RPARENT Block {
        $$ = create_syntax_node("FuncDef", @$.first_line, 6, $1, $2, $3, $4, $5, $6);
    }
    | BType ID LPARENT RPARENT Block {
        TreeNode *ft = create_syntax_node("FuncType", @1.first_line, 1, $1);
        $$ = create_syntax_node("FuncDef", @$.first_line, 5, ft, $2, $3, $4, $5);
    }
    | BType ID LPARENT FuncFParams RPARENT Block {
        TreeNode *ft = create_syntax_node("FuncType", @1.first_line, 1, $1);
        $$ = create_syntax_node("FuncDef", @$.first_line, 6, ft, $2, $3, $4, $5, $6);
    }
    ;

/* 函数类型 - 仅用于void */
FuncType
    : VOIDTK { $$ = create_syntax_node("FuncType", @$.first_line, 1, $1); }
    ;

/* 函数形参表 */
FuncFParams
    : FuncFParam { $$ = create_syntax_node("FuncFParams", @$.first_line, 1, $1); }
    | FuncFParams COMMA FuncFParam {
        $$ = create_syntax_node("FuncFParams", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 函数形参 */
FuncFParam
    : BType ID { $$ = create_syntax_node("FuncFParam", @$.first_line, 2, $1, $2); }
    | BType ID LBRACK RBRACK {
        $$ = create_syntax_node("FuncFParam", @$.first_line, 4, $1, $2, $3, $4);
    }
    | BType ID LBRACK RBRACK ArrayDimList {
        $$ = create_syntax_node("FuncFParam", @$.first_line, 5, $1, $2, $3, $4, $5);
    }
    ;

/* 语句块 */
Block
    : LBRACE BlockItemList RBRACE {
        $$ = create_syntax_node("Block", @$.first_line, 3, $1, $2, $3);
    }
    ;

BlockItemList
    : /* empty */ { $$ = NULL; }
    | BlockItemList BlockItem {
        if ($1 == NULL) {
            $$ = $2;
        } else {
            $$ = create_syntax_node("BlockItemList", @$.first_line, 2, $1, $2);
        }
    }
    ;

/* 语句块项 */
BlockItem
    : Decl { $$ = create_syntax_node("BlockItem", @$.first_line, 1, $1); }
    | Stmt { $$ = create_syntax_node("BlockItem", @$.first_line, 1, $1); }
    ;

/* 语句 */
Stmt
    : LVal ASSIGN Exp SEMICN {
        $$ = create_syntax_node("Stmt", @$.first_line, 4, $1, $2, $3, $4);
    }
    | SEMICN { $$ = create_syntax_node("Stmt", @$.first_line, 1, $1); }
    | Exp SEMICN { $$ = create_syntax_node("Stmt", @$.first_line, 2, $1, $2); }
    | Block { $$ = create_syntax_node("Stmt", @$.first_line, 1, $1); }
    | IFTK LPARENT Cond RPARENT Stmt %prec LOWER_THAN_ELSE {
        $$ = create_syntax_node("Stmt", @$.first_line, 5, $1, $2, $3, $4, $5);
    }
    | IFTK LPARENT Cond RPARENT Stmt ELSETK Stmt {
        $$ = create_syntax_node("Stmt", @$.first_line, 7, $1, $2, $3, $4, $5, $6, $7);
    }
    | WHILETK LPARENT Cond RPARENT Stmt {
        $$ = create_syntax_node("Stmt", @$.first_line, 5, $1, $2, $3, $4, $5);
    }
    | BREAKTK SEMICN { $$ = create_syntax_node("Stmt", @$.first_line, 2, $1, $2); }
    | CONTINUETK SEMICN { $$ = create_syntax_node("Stmt", @$.first_line, 2, $1, $2); }
    | RETURNTK SEMICN { $$ = create_syntax_node("Stmt", @$.first_line, 2, $1, $2); }
    | RETURNTK Exp SEMICN {
        $$ = create_syntax_node("Stmt", @$.first_line, 3, $1, $2, $3);
    }
    /* 错误恢复：缺少分号 */
    | LVal ASSIGN Exp error {
        printf("Error type B at Line %d: Missing \";\".\n", yylineno);
        error_count++;
        $$ = NULL;
        yyerrok;
    }
    /* 错误恢复：if语句后缺少分号 */
    | IFTK LPARENT Cond RPARENT LVal ASSIGN Exp ELSETK Stmt {
        printf("Error type B at Line %d: Missing \";\".\n", yylineno - 2);
        error_count++;
        $$ = NULL;
    }
    ;

/* 表达式 */
Exp
    : AddExp { $$ = create_syntax_node("Exp", @$.first_line, 1, $1); }
    ;

/* 条件表达式 */
Cond
    : LOrExp { $$ = create_syntax_node("Cond", @$.first_line, 1, $1); }
    ;

/* 左值表达式 */
LVal
    : ID { $$ = create_syntax_node("LVal", @$.first_line, 1, $1); }
    | ID ExpList { $$ = create_syntax_node("LVal", @$.first_line, 2, $1, $2); }
    ;

ExpList
    : LBRACK Exp RBRACK { $$ = create_syntax_node("ExpList", @$.first_line, 3, $1, $2, $3); }
    | ExpList LBRACK Exp RBRACK {
        $$ = create_syntax_node("ExpList", @$.first_line, 4, $1, $2, $3, $4);
    }
    /* 错误恢复：缺少 ] - 恢复到分号 */
    | LBRACK Exp error SEMICN {
        printf("Error type B at Line %d: Missing \"]\".\n", yylineno);
        error_count++;
        $$ = NULL;
        yyerrok;
    }
    | LBRACK Exp COMMA Exp RBRACK {
        printf("Error type B at Line %d: Missing \"]\".\n", yylineno);
        error_count++;
        $$ = NULL;
    }
    ;

/* 基本表达式 */
PrimaryExp
    : LPARENT Exp RPARENT {
        $$ = create_syntax_node("PrimaryExp", @$.first_line, 3, $1, $2, $3);
    }
    | LVal { $$ = create_syntax_node("PrimaryExp", @$.first_line, 1, $1); }
    | Number { $$ = create_syntax_node("PrimaryExp", @$.first_line, 1, $1); }
    ;

/* 数值 */
Number
    : INTCON { $$ = create_syntax_node("Number", @$.first_line, 1, $1); }
    | FLOATCON { $$ = create_syntax_node("Number", @$.first_line, 1, $1); }
    ;

/* 一元表达式 */
UnaryExp
    : PrimaryExp { $$ = create_syntax_node("UnaryExp", @$.first_line, 1, $1); }
    | ID LPARENT RPARENT {
        $$ = create_syntax_node("UnaryExp", @$.first_line, 3, $1, $2, $3);
    }
    | ID LPARENT FuncRParams RPARENT {
        $$ = create_syntax_node("UnaryExp", @$.first_line, 4, $1, $2, $3, $4);
    }
    | UnaryOp UnaryExp {
        $$ = create_syntax_node("UnaryExp", @$.first_line, 2, $1, $2);
    }
    ;

/* 单目运算符 */
UnaryOp
    : PLUS { $$ = create_syntax_node("UnaryOp", @$.first_line, 1, $1); }
    | MINU { $$ = create_syntax_node("UnaryOp", @$.first_line, 1, $1); }
    | NOT { $$ = create_syntax_node("UnaryOp", @$.first_line, 1, $1); }
    ;

/* 函数实参表 */
FuncRParams
    : Exp { $$ = create_syntax_node("FuncRParams", @$.first_line, 1, $1); }
    | FuncRParams COMMA Exp {
        $$ = create_syntax_node("FuncRParams", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 乘除模表达式 */
MulExp
    : UnaryExp { $$ = create_syntax_node("MulExp", @$.first_line, 1, $1); }
    | MulExp MULT UnaryExp {
        $$ = create_syntax_node("MulExp", @$.first_line, 3, $1, $2, $3);
    }
    | MulExp DIV UnaryExp {
        $$ = create_syntax_node("MulExp", @$.first_line, 3, $1, $2, $3);
    }
    | MulExp MOD UnaryExp {
        $$ = create_syntax_node("MulExp", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 加减表达式 */
AddExp
    : MulExp { $$ = create_syntax_node("AddExp", @$.first_line, 1, $1); }
    | AddExp PLUS MulExp {
        $$ = create_syntax_node("AddExp", @$.first_line, 3, $1, $2, $3);
    }
    | AddExp MINU MulExp {
        $$ = create_syntax_node("AddExp", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 关系表达式 */
RelExp
    : AddExp { $$ = create_syntax_node("RelExp", @$.first_line, 1, $1); }
    | RelExp LSS AddExp {
        $$ = create_syntax_node("RelExp", @$.first_line, 3, $1, $2, $3);
    }
    | RelExp GRE AddExp {
        $$ = create_syntax_node("RelExp", @$.first_line, 3, $1, $2, $3);
    }
    | RelExp LEQ AddExp {
        $$ = create_syntax_node("RelExp", @$.first_line, 3, $1, $2, $3);
    }
    | RelExp GEQ AddExp {
        $$ = create_syntax_node("RelExp", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 相等性表达式 */
EqExp
    : RelExp { $$ = create_syntax_node("EqExp", @$.first_line, 1, $1); }
    | EqExp EQL RelExp {
        $$ = create_syntax_node("EqExp", @$.first_line, 3, $1, $2, $3);
    }
    | EqExp NEQ RelExp {
        $$ = create_syntax_node("EqExp", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 逻辑与表达式 */
LAndExp
    : EqExp { $$ = create_syntax_node("LAndExp", @$.first_line, 1, $1); }
    | LAndExp AND EqExp {
        $$ = create_syntax_node("LAndExp", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 逻辑或表达式 */
LOrExp
    : LAndExp { $$ = create_syntax_node("LOrExp", @$.first_line, 1, $1); }
    | LOrExp OR LAndExp {
        $$ = create_syntax_node("LOrExp", @$.first_line, 3, $1, $2, $3);
    }
    ;

/* 常量表达式 */
ConstExp
    : AddExp { $$ = create_syntax_node("ConstExp", @$.first_line, 1, $1); }
    ;

%%

/* 错误处理函数 */
void yyerror(const char *msg) {
    /* 自定义错误恢复规则会输出具体错误信息，这里不重复输出 */
    (void)msg;
}

/* 主函数 */
int main(int argc, char **argv) {
#ifdef _WIN32
    system("chcp 65001 > nul");
#endif

    if (argc > 1) {
        FILE *file = fopen(argv[1], "r");
        if (!file) {
            fprintf(stderr, "Error: Cannot open file %s\n", argv[1]);
            return 1;
        }
        yyin = file;
    }

    int parse_result = yyparse();

    if (error_count == 0 && syntax_tree != NULL) {
        print_tree(syntax_tree, 0);
    } else if (syntax_tree == NULL && error_count == 0) {
        fprintf(stderr, "Warning: Parse completed but no syntax tree was built.\n");
    }

    if (syntax_tree) {
        free_tree(syntax_tree);
    }

    if (argc > 1) {
        fclose(yyin);
    }

    return error_count > 0 ? 1 : 0;
}

