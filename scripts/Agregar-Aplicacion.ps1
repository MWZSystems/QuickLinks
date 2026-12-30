# Da de alta una aplicación en el portal directamente en la base de QuickLinks. Si ya existe, no la cambia.
# Necesita PowerShell 7. La contraseña de la base se pide una sola vez, oculta, y queda en los secretos de usuario de este equipo.
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Nombre,
    [Parameter(Mandatory)][string]$Enlace,
    [Parameter(Mandatory)][string]$Descripcion,
    [Parameter(Mandatory)][string]$Categoria,
    [string]$Version,
    [string]$Servidor = 'sql1004.site4now.net',
    [string]$Base = 'db_acaa35_quicklink',
    [string]$Usuario = 'db_acaa35_quicklink_admin',
    # Solo para pruebas: usa esta base de LocalDB y no toca los secretos.
    [string]$LocalDb
)

$ErrorActionPreference = 'Stop'
$proyecto = Join-Path $PSScriptRoot '..\QuickLinks\QuickLinks.csproj'
$clave = 'ConnectionStrings:QuickLinksDb'

if ($LocalDb) {
    $cadena = "Server=(localdb)\MSSQLLocalDB;Database=$LocalDb;Integrated Security=True"
}
else {
    $id = ([xml](Get-Content $proyecto -Raw)).SelectSingleNode('//UserSecretsId').InnerText
    $archivo = Join-Path $env:APPDATA "Microsoft\UserSecrets\$id\secrets.json"
    $secretos = if (Test-Path $archivo) { Get-Content $archivo -Raw | ConvertFrom-Json -AsHashtable } else { @{} }
    $cadena = $secretos[$clave]
    if (-not $cadena) {
        $segura = Read-Host "Contraseña de $Usuario en $Servidor" -AsSecureString
        $datos = [System.Data.SqlClient.SqlConnectionStringBuilder]::new()
        $datos['Data Source'] = $Servidor
        $datos['Initial Catalog'] = $Base
        $datos['User ID'] = $Usuario
        $datos['Password'] = [Net.NetworkCredential]::new('', $segura).Password
        $datos['Encrypt'] = $true
        $datos['TrustServerCertificate'] = $true
        $cadena = $datos.ConnectionString

        # Solo se guarda una contraseña que sí abre la base.
        $prueba = [System.Data.SqlClient.SqlConnection]::new($cadena)
        try { $prueba.Open() } finally { $prueba.Dispose() }
        $secretos[$clave] = $cadena
        New-Item -ItemType Directory -Path (Split-Path $archivo) -Force -WhatIf:$false | Out-Null
        $secretos | ConvertTo-Json | Set-Content $archivo -Encoding utf8NoBOM -WhatIf:$false
        'CONEXION_GUARDADA'
    }
}

$sql = @'
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @UserId INT = (SELECT MIN(PKUser) FROM dbo.SC_Users WHERE Available = 1);
    DECLARE @ApplicationId INT, @CategoryId INT;

    IF EXISTS (SELECT 1 FROM dbo.CT_Applications WHERE ApplicationName = @Nombre)
        THROW 50001, N'Ya existe una aplicación con ese nombre; no se cambió nada.', 1;

    INSERT INTO dbo.CT_Applications (ApplicationName, ApplicationVersion, ApplicationDescription, ApplicationLink, FKUserUpdater)
    VALUES (@Nombre, NULLIF(@Version, N''), @Descripcion, @Enlace, @UserId);
    SET @ApplicationId = SCOPE_IDENTITY();

    -- El portal solo muestra aplicaciones con una categoría activa.
    SELECT @CategoryId = PKCategory FROM dbo.CT_Categories WHERE Name = @Categoria;
    IF @CategoryId IS NULL
    BEGIN
        INSERT INTO dbo.CT_Categories (Name, FKUserUpdater) VALUES (@Categoria, @UserId);
        SET @CategoryId = SCOPE_IDENTITY();
    END;

    INSERT INTO dbo.CT_CategoryApplications (FKCategory, FKApplication, FKUserUpdater)
    VALUES (@CategoryId, @ApplicationId, @UserId);

    -- Todos los edificios activos, para que no se pierda al filtrar por sitio o edificio.
    INSERT INTO dbo.SY_ApplicationLocation (FKApplication, FKBuilding, FKUserUpdater)
    SELECT @ApplicationId, PKBuilding, @UserId FROM dbo.CT_Buildings WHERE Available = 1;

    IF @Simular = 1 ROLLBACK TRANSACTION; ELSE COMMIT TRANSACTION;
    SELECT @ApplicationId;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
'@

$simular = -not $PSCmdlet.ShouldProcess($Base, "Dar de alta $Nombre")
$conexion = [System.Data.SqlClient.SqlConnection]::new($cadena)
try {
    $conexion.Open()
    $comando = $conexion.CreateCommand()
    $comando.CommandText = $sql
    foreach ($dato in @{ Nombre = $Nombre; Enlace = $Enlace; Descripcion = $Descripcion; Categoria = $Categoria; Version = "$Version" }.GetEnumerator()) {
        $comando.Parameters.Add("@$($dato.Key)", [Data.SqlDbType]::NVarChar, 500).Value = $dato.Value
    }
    $comando.Parameters.Add('@Simular', [Data.SqlDbType]::Bit).Value = $simular
    $numero = $comando.ExecuteScalar()
}
finally { $conexion.Dispose() }
if ($simular) { 'SIMULACION_CORRECTA: no se guardó nada' } else { "ALTA_COMPLETA: $Nombre, número $numero" }
