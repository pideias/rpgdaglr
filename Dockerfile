FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY RpgTable.Api/RpgTable.Api.csproj RpgTable.Api/
RUN dotnet restore RpgTable.Api/RpgTable.Api.csproj

COPY RpgTable.Api/ RpgTable.Api/
COPY rpg_table_app/assets/map_asset_registry.json rpg_table_app/assets/map_asset_registry.json
WORKDIR /src/RpgTable.Api
RUN dotnet publish RpgTable.Api.csproj \
    --configuration Release \
    --output /app/publish \
    --no-restore \
    /p:UseAppHost=false

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app
COPY --from=build /app/publish/ ./

ENV ASPNETCORE_URLS=http://0.0.0.0:10000
EXPOSE 10000
ENTRYPOINT ["dotnet", "RpgTable.Api.dll"]
