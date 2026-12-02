"""Pedidos por canal - COMERCIAL (owner's rights).

The app owner role reads the data; viewers only need the app.
"""
import streamlit as st

st.set_page_config(page_title="Pedidos por canal", layout="wide")
conn = st.connection("snowflake")

conn.session().sql("USE WAREHOUSE VWH_STREAMLIT").collect()

@st.cache_data(ttl=600)
def load_orders():
    return conn.query(
        "SELECT region, channel, orders, revenue FROM DB_STREAMLIT.DEMO_DATA.ORDERS ORDER BY region, channel"
    )


st.title("Pedidos por canal")
orders = load_orders()
all_channels = sorted(orders["CHANNEL"].unique())
channels = st.multiselect("Canal", all_channels, default=all_channels)
view = orders[orders["CHANNEL"].isin(channels)]

by_region = view.groupby("REGION", as_index=False)["ORDERS"].sum()
st.bar_chart(by_region, x="REGION", y="ORDERS")

by_channel = (
    view.groupby("CHANNEL", as_index=False)[["ORDERS", "REVENUE"]]
    .sum()
    .sort_values("ORDERS", ascending=False)
)
st.dataframe(by_channel, hide_index=True)
