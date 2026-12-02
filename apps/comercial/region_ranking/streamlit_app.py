import altair as alt
import streamlit as st

st.set_page_config(page_title="Ranking de regiones", layout="wide")
st.title("Ranking de regiones")

conn = st.connection("snowflake")
conn.session().sql("USE WAREHOUSE VWH_STREAMLIT").collect()


@st.cache_data(ttl=600)
def load_orders():
    return conn.query(
        "SELECT REGION, CHANNEL, ORDERS, REVENUE FROM DB_STREAMLIT.DEMO_DATA.ORDERS",
        ttl=0,
    )


df = load_orders()

channels = sorted(df["CHANNEL"].dropna().unique())
selected = st.multiselect("Canal", channels, default=channels)
metric = st.radio("Métrica", ["REVENUE", "ORDERS"], horizontal=True,
                  format_func=lambda m: "Ingresos" if m == "REVENUE" else "Pedidos")

ranking = (
    df[df["CHANNEL"].isin(selected)]
    .groupby("REGION", as_index=False)[["ORDERS", "REVENUE"]]
    .sum()
    .sort_values(metric, ascending=False)
)

if ranking.empty:
    st.info("No hay datos para los canales seleccionados.")
    st.stop()

chart = (
    alt.Chart(ranking)
    .mark_bar()
    .encode(
        x=alt.X(f"{metric}:Q", title="Ingresos" if metric == "REVENUE" else "Pedidos"),
        y=alt.Y("REGION:N", sort="-x", title="Región"),
        tooltip=["REGION", "ORDERS", "REVENUE"],
    )
)
st.altair_chart(chart, use_container_width=True)
st.dataframe(ranking.reset_index(drop=True), use_container_width=True)