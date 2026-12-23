// Cidade RP Mobile - gamemode para open.mp (SA-MP)
#include <open.mp>

#define D_REG 1
#define D_LOGIN 2
#define D_MENU 3
#define D_DEP 4
#define D_SAQ 5

new bool:Logado[MAX_PLAYERS], Grana[MAX_PLAYERS], Banco[MAX_PLAYERS], Emprego[MAX_PLAYERS];
new Pena[MAX_PLAYERS], Carro[MAX_PLAYERS], bool:Entrega[MAX_PLAYERS], bool:Morreu[MAX_PLAYERS];
new Erros[MAX_PLAYERS], Hash[MAX_PLAYERS][65], Salt[MAX_PLAYERS][17];

new const Cargos[4][16] = {"Desempregado", "Entregador", "Policial", "Médico"};
new const Skins[4] = {7, 155, 280, 274};
new const Salarios[4] = {100, 200, 500, 500};
new const Float:Entregas[3][3] = {{2495.0,-1687.0,13.3}, {2105.0,-1806.0,13.5}, {1833.0,-1842.0,13.5}};

forward Segundo();
forward Salario();

main() {}

stock Arquivo(playerid, str[], len)
{
    new nome[MAX_PLAYER_NAME];
    GetPlayerName(playerid, nome, sizeof nome);
    format(str, len, "conta_%s.txt", nome);
}

stock Salvar(playerid)
{
    if (!Logado[playerid]) return;
    new arq[48], linha[128];
    Arquivo(playerid, arq, sizeof arq);
    new File:f = fopen(arq, io_write);
    if (!f) return;
    format(linha, sizeof linha, "%s\n%s\n%d\n%d\n%d\n%d\n", Salt[playerid], Hash[playerid],
        Grana[playerid], Banco[playerid], Emprego[playerid], Pena[playerid]);
    fwrite(f, linha);
    fclose(f);
}

stock Linha(File:f, str[], len)
{
    str[0] = EOS;
    fread(f, str, len);
    new i = strlen(str);
    while (i > 0 && str[i-1] <= ' ') str[--i] = EOS;
}

stock bool:Carregar(playerid)
{
    new arq[48], l[80];
    Arquivo(playerid, arq, sizeof arq);
    new File:f = fopen(arq, io_read);
    if (!f) return false;
    Linha(f, Salt[playerid], 17);
    Linha(f, Hash[playerid], 65);
    Linha(f, l, sizeof l); Grana[playerid] = strval(l);
    Linha(f, l, sizeof l); Banco[playerid] = strval(l);
    Linha(f, l, sizeof l); Emprego[playerid] = strval(l);
    Linha(f, l, sizeof l); Pena[playerid] = strval(l);
    fclose(f);
    return true;
}

stock Dinheiro(playerid, v)
{
    Grana[playerid] += v;
    ResetPlayerMoney(playerid);
    GivePlayerMoney(playerid, Grana[playerid]);
}

stock bool:Perto(playerid, Float:x, Float:y, Float:z, Float:d = 4.0)
{
    return GetPlayerInterior(playerid) == 0 && IsPlayerInRangeOfPoint(playerid, d, x, y, z);
}

stock Local(playerid, cor, const texto[])
{
    new Float:x, Float:y, Float:z;
    GetPlayerPos(playerid, x, y, z);
    for (new i = 0; i < MAX_PLAYERS; i++)
        if (IsPlayerConnected(i) && GetPlayerInterior(i) == GetPlayerInterior(playerid)
            && IsPlayerInRangeOfPoint(i, 20.0, x, y, z))
            SendClientMessage(i, cor, texto);
}

stock Preso(playerid)
{
    SetPlayerInterior(playerid, 6);
    SetPlayerPos(playerid, 264.1, 77.8, 1001.0);
    ResetPlayerWeapons(playerid);
}

stock Entrar(playerid)
{
    Logado[playerid] = true;
    Dinheiro(playerid, 0);
    SetSpawnInfo(playerid, NO_TEAM, Skins[Emprego[playerid]], 1760.0, -1897.0, 13.6, 270.0);
    TogglePlayerSpectating(playerid, false);
    SendClientMessage(playerid, -1, "Bem-vindo! Use /menu");
}

stock TelaLogin(playerid)
{
    new arq[48];
    Arquivo(playerid, arq, sizeof arq);
    if (fexist(arq))
        ShowPlayerDialog(playerid, D_LOGIN, DIALOG_STYLE_PASSWORD, "Entrar", "Digite sua senha:", "Entrar", "Sair");
    else
        ShowPlayerDialog(playerid, D_REG, DIALOG_STYLE_PASSWORD, "Criar conta", "Crie uma senha (6+ letras):", "Criar", "Sair");
}

stock Menu(playerid)
{
    ShowPlayerDialog(playerid, D_MENU, DIALOG_STYLE_LIST, "Menu da Cidade",
        "Ver saldo\nDepositar (banco)\nSacar (banco)\nPegar emprego de entregador (prefeitura)\nFazer entrega\nAlugar carro ($200)",
        "OK", "Fechar");
}

public OnGameModeInit()
{
    SetGameModeText("Cidade RP");
    Create3DTextLabel("BANCO\nUse /menu", 0x33CCFFFF, 1462.0, -1012.0, 26.8, 30.0, 0);
    Create3DTextLabel("PREFEITURA\nUse /menu", 0x33CCFFFF, 1481.0, -1766.0, 18.8, 30.0, 0);
    SetTimer("Segundo", 1000, true);
    SetTimer("Salario", 600000, true);
    return 1;
}

public OnPlayerConnect(playerid)
{
    Logado[playerid] = false;
    Entrega[playerid] = Morreu[playerid] = false;
    Grana[playerid] = 500;
    Banco[playerid] = Emprego[playerid] = Pena[playerid] = Erros[playerid] = 0;
    Carro[playerid] = INVALID_VEHICLE_ID;
    TogglePlayerSpectating(playerid, true);
    SetPlayerMapIcon(playerid, 0, 1462.0, -1012.0, 26.8, 52, 0);
    SetPlayerMapIcon(playerid, 1, 1481.0, -1766.0, 18.8, 56, 0);
    TelaLogin(playerid);
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    Salvar(playerid);
    Logado[playerid] = false;
    if (Carro[playerid] != INVALID_VEHICLE_ID) DestroyVehicle(Carro[playerid]);
    return 1;
}

public OnPlayerRequestClass(playerid, classid)
{
    return 1;
}

public OnPlayerSpawn(playerid)
{
    if (!Logado[playerid]) return Kick(playerid);
    if (Pena[playerid] > 0) Preso(playerid);
    else if (Morreu[playerid])
    {
        SetPlayerInterior(playerid, 0);
        SetPlayerPos(playerid, 1177.0, -1323.0, 14.1);
    }
    Morreu[playerid] = false;
    return 1;
}

public OnPlayerDeath(playerid, killerid, WEAPON:reason)
{
    Morreu[playerid] = true;
    return 1;
}

public OnDialogResponse(playerid, dialogid, response, listitem, inputtext[])
{
    if (dialogid == D_REG || dialogid == D_LOGIN)
    {
        if (Logado[playerid]) return 1;
        if (!response) return Kick(playerid);
        new h[65];
        if (dialogid == D_REG)
        {
            if (strlen(inputtext) < 6) { TelaLogin(playerid); return 1; }
            for (new i = 0; i < 16; i++) Salt[playerid][i] = 'a' + random(26);
            Salt[playerid][16] = EOS;
            SHA256_PassHash(inputtext, Salt[playerid], Hash[playerid], 65);
            Entrar(playerid);
            Salvar(playerid);
            return 1;
        }
        if (!Carregar(playerid)) { TelaLogin(playerid); return 1; }
        SHA256_PassHash(inputtext, Salt[playerid], h, sizeof h);
        if (strcmp(h, Hash[playerid]))
        {
            if (++Erros[playerid] >= 3) return Kick(playerid);
            TelaLogin(playerid);
            return 1;
        }
        Entrar(playerid);
        return 1;
    }
    if (!response || !Logado[playerid]) return 1;

    if (dialogid == D_DEP || dialogid == D_SAQ)
    {
        new v = strval(inputtext);
        if (!Perto(playerid, 1462.0, -1012.0, 26.8)) return SendClientMessage(playerid, -1, "Vá até o banco.");
        if (v <= 0 || (dialogid == D_DEP && v > Grana[playerid]) || (dialogid == D_SAQ && v > Banco[playerid]))
            return SendClientMessage(playerid, -1, "Valor inválido.");
        if (dialogid == D_DEP) { Banco[playerid] += v; Dinheiro(playerid, -v); }
        else { Banco[playerid] -= v; Dinheiro(playerid, v); }
        Salvar(playerid);
        return SendClientMessage(playerid, -1, "Operação feita.");
    }
    if (dialogid != D_MENU) return 1;

    switch (listitem)
    {
        case 0:
        {
            new s[96];
            format(s, sizeof s, "Carteira: $%d | Banco: $%d | %s", Grana[playerid], Banco[playerid], Cargos[Emprego[playerid]]);
            SendClientMessage(playerid, -1, s);
        }
        case 1: ShowPlayerDialog(playerid, D_DEP, DIALOG_STYLE_INPUT, "Depositar", "Quanto?", "OK", "Voltar");
        case 2: ShowPlayerDialog(playerid, D_SAQ, DIALOG_STYLE_INPUT, "Sacar", "Quanto?", "OK", "Voltar");
        case 3:
        {
            if (!Perto(playerid, 1481.0, -1766.0, 18.8)) return SendClientMessage(playerid, -1, "Vá até a prefeitura.");
            Emprego[playerid] = 1;
            SetPlayerSkin(playerid, Skins[1]);
            SendClientMessage(playerid, -1, "Você agora é entregador.");
        }
        case 4:
        {
            if (Emprego[playerid] != 1 || Pena[playerid] || Entrega[playerid])
                return SendClientMessage(playerid, -1, "Não é possível agora.");
            new d = random(sizeof Entregas);
            Entrega[playerid] = true;
            SetPlayerCheckpoint(playerid, Entregas[d][0], Entregas[d][1], Entregas[d][2], 4.0);
            SendClientMessage(playerid, -1, "Siga o ponto vermelho no mapa.");
        }
        case 5:
        {
            if (Pena[playerid] || GetPlayerInterior(playerid) || IsPlayerInAnyVehicle(playerid) || Grana[playerid] < 200)
                return SendClientMessage(playerid, -1, "Não é possível alugar agora.");
            new Float:x, Float:y, Float:z;
            GetPlayerPos(playerid, x, y, z);
            if (Carro[playerid] != INVALID_VEHICLE_ID) DestroyVehicle(Carro[playerid]);
            Carro[playerid] = CreateVehicle(410, x + 3.0, y, z + 0.5, 0.0, -1, -1, -1);
            Dinheiro(playerid, -200);
        }
    }
    return 1;
}

public OnPlayerEnterCheckpoint(playerid)
{
    if (!Entrega[playerid]) return 1;
    Entrega[playerid] = false;
    DisablePlayerCheckpoint(playerid);
    Dinheiro(playerid, 300);
    SendClientMessage(playerid, -1, "Entrega concluída: +$300");
    return 1;
}

public OnPlayerText(playerid, text[])
{
    if (!Logado[playerid]) return 0;
    new nome[MAX_PLAYER_NAME], s[160];
    GetPlayerName(playerid, nome, sizeof nome);
    format(s, sizeof s, "%s diz: %s", nome, text);
    Local(playerid, 0xE6E6E6FF, s);
    return 0;
}

public OnPlayerCommandText(playerid, cmdtext[])
{
    if (!Logado[playerid]) return 1;
    new cmd[20], p[128], nome[MAX_PLAYER_NAME], s[180];
    new pos = strfind(cmdtext, " ");
    if (pos == -1) strcat(cmd, cmdtext);
    else
    {
        strmid(cmd, cmdtext, 0, pos);
        strcat(p, cmdtext[pos + 1]);
    }
    GetPlayerName(playerid, nome, sizeof nome);

    if (!strcmp(cmd, "/menu", true)) { Menu(playerid); return 1; }
    if (!strcmp(cmd, "/me", true))
    {
        format(s, sizeof s, "* %s %s", nome, p);
        Local(playerid, 0xC882FFFF, s);
        return 1;
    }
    // Daqui para baixo: /comando ID [número]
    new alvo = strval(p), esp = strfind(p, " "), n = 0;
    if (esp != -1) n = strval(p[esp + 1]);

    if (!strcmp(cmd, "/contratar", true))
    {
        if (!IsPlayerAdmin(playerid)) return 1;
        if (!p[0] || !IsPlayerConnected(alvo) || !Logado[alvo] || esp == -1 || n < 0 || n > 3)
            return SendClientMessage(playerid, -1, "/contratar ID cargo (0 nada, 2 polícia, 3 médico)");
        Emprego[alvo] = n;
        SetPlayerSkin(alvo, Skins[n]);
        SendClientMessage(alvo, -1, "Seu emprego foi alterado.");
        return 1;
    }

    new bool:prender = !strcmp(cmd, "/prender", true), bool:curar = !strcmp(cmd, "/curar", true);
    if (!prender && !curar) return 0;
    if (Emprego[playerid] != (prender ? 2 : 3) || Pena[playerid]) return 1;
    new Float:x, Float:y, Float:z;
    if (!p[0] || alvo == playerid || !IsPlayerConnected(alvo) || !Logado[alvo])
        return SendClientMessage(playerid, -1, "ID inválido.");
    GetPlayerPos(alvo, x, y, z);
    if (GetPlayerInterior(alvo) != GetPlayerInterior(playerid) || !IsPlayerInRangeOfPoint(playerid, 4.0, x, y, z))
        return SendClientMessage(playerid, -1, "Chegue mais perto.");
    if (curar) { SetPlayerHealth(alvo, 100.0); return 1; }
    if (n < 1 || n > 30 || Pena[alvo]) return SendClientMessage(playerid, -1, "/prender ID minutos (1 a 30)");
    Pena[alvo] = n * 60;
    Entrega[alvo] = false;
    DisablePlayerCheckpoint(alvo);
    RemovePlayerFromVehicle(alvo);
    Preso(alvo);
    return 1;
}

public Segundo()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !Logado[i] || Pena[i] <= 0) continue;
        if (--Pena[i] == 0)
        {
            SetPlayerInterior(i, 0);
            SetPlayerPos(i, 1554.0, -1675.0, 16.2);
            SendClientMessage(i, -1, "Você está livre.");
        }
    }
}

public Salario()
{
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (!IsPlayerConnected(i) || !Logado[i] || Pena[i]) continue;
        Dinheiro(i, Salarios[Emprego[i]]);
        SendClientMessage(i, -1, "Salário recebido.");
        Salvar(i);
    }
}
