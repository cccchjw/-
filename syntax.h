/* syntax.h - 语法树节点定义 */
#ifndef SYNTAX_H
#define SYNTAX_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* 节点类型 */
typedef enum {
    NODE_SYNTAX,    /* 语法单元（非终结符） */
    NODE_TOKEN      /* 词法单元（终结符） */
} NodeType;

/* 语法树节点 */
typedef struct TreeNode {
    NodeType type;              /* 节点类型 */
    char *name;                 /* 节点名称 */
    int lineno;                 /* 行号 */
    char *value;                /* 值（用于标识符、常量等） */
    int is_empty;               /* 是否产生空（ε） */
    struct TreeNode *child;     /* 第一个子节点 */
    struct TreeNode *sibling;   /* 下一个兄弟节点 */
} TreeNode;

/* 全局变量声明 */
extern int yylineno;
extern int error_count;
extern TreeNode *syntax_tree;

/* 函数声明 */
TreeNode *create_syntax_node(const char *name, int lineno, int child_count, ...);
TreeNode *create_token_node(const char *name, int lineno, const char *value);
void print_tree(TreeNode *node, int depth);
void free_tree(TreeNode *node);

/* 辅助函数 */
int convert_octal(char *str);
int convert_hex(char *str);

#endif /* SYNTAX_H */

